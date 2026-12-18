# frozen_string_literal: true

# == Schema Information
#
# Table name: images
#
#  id          :bigint           not null, primary key
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  universe_id :bigint           not null
#
# Indexes
#
#  index_images_on_universe_id_and_created_at  (universe_id,created_at)
#
# Foreign Keys
#
#  fk_rails_...  (universe_id => universes.id)
#
require "rails_helper"
RSpec.describe Image, type: :model do
  subject(:image) { create(:image, universe: universe) }

  let(:owner) { create(:user) }
  let(:universe) { create(:universe, owner: owner) }

  describe "associations" do
    it { is_expected.to belong_to(:universe).inverse_of(:images) }
    it { is_expected.to have_many(:appearances).dependent(:destroy).inverse_of(:image) }
    it { is_expected.to have_many(:characters).through(:appearances) }
    it { is_expected.to have_one_attached(:image_file) }
  end

  describe "validations" do
    it "is valid with all required attributes" do
      expect(image).to be_valid
    end

    it "is invalid without an attached image file" do
      new_image = build(:image, universe: universe)
      new_image.image_file.detach
      expect(new_image).not_to be_valid
      expect(new_image.errors[:image_file]).to be_present
    end

    it "adds an error when the attachment signature is invalid" do
      new_image = build(:image, universe: universe)
      allow(new_image.image_file)
        .to receive(:attached?).and_raise(ActiveSupport::MessageVerifier::InvalidSignature.new("bad sig"))

      new_image.validate

      expect(new_image.errors[:image_file].join).to include("invalid data")
    end

    def build_with_file(bytes, filename, content_type)
      build(:image, universe: universe).tap do |new_image|
        new_image.image_file.attach(io: StringIO.new(bytes), filename: filename, content_type: content_type)
      end
    end

    it "accepts a PNG" do
      png = Vips::Image.black(2, 2).pngsave_buffer

      expect(build_with_file(png, "picture.png", "image/png")).to be_valid
    end

    [
      ["an HTML page", "<!DOCTYPE html><html><body><script>alert(1)</script></body></html>", "page.html", "text/html"],
      ["an SVG", '<svg xmlns="http://www.w3.org/2000/svg"><script>alert(1)</script></svg>', "picture.svg",
       "image/svg+xml"],
      ["JavaScript", "alert(1);", "script.js", "text/javascript"],
      ["an HTML page named and declared as a JPEG", "<!DOCTYPE html><html><body>x</body></html>", "page.jpg",
       "image/jpeg"]
    ].each do |label, bytes, filename, content_type|
      it "refuses #{label}" do
        new_image = build_with_file(bytes, filename, content_type)

        expect(new_image).not_to be_valid
        expect(new_image.errors[:image_file]).to include("must be a JPEG, PNG, GIF, WebP or AVIF image")
      end
    end
  end

  describe "#favorited_by?" do
    it "returns false for nil user" do
      expect(image.favorited_by?(nil)).to be(false)
    end

    it "returns true when an ImageFavorite exists" do
      user = create(:user)
      create(:image_favorite, user: user, image: image)
      expect(image.favorited_by?(user)).to be(true)
    end
  end

  describe "callbacks" do
    it "sets a random filename after creation" do
      filename = image.image_file.blob.filename.to_s
      expect(filename).not_to eq("test_image.jpg")
      expect(filename).to match(/\A[0-9a-f-]+\.jpg\z/)
    end

    it "names the file by its type, not by the name it came with" do
      png = Vips::Image.black(2, 2).pngsave_buffer
      new_image = build(:image, universe: universe)
      new_image.image_file.attach(io: StringIO.new(png), filename: "picture.jpeg", content_type: "image/jpeg")
      new_image.save!

      expect(new_image.image_file.blob.filename.to_s).to match(/\A[0-9a-f-]+\.png\z/)
    end
  end
end
