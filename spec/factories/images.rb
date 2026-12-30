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
FactoryBot.define do
  factory :image do
    universe

    after(:build) do |image|
      # file_fixture is not available inside a factory.
      file_path = Rails.root.join("spec/fixtures/files/test_image.jpg") # rubocop:disable RSpecRails/FileFixture
      image.image_file.attach(
        io: File.open(file_path),
        filename: "test_image.jpg",
        content_type: "image/jpeg"
      )
    end
  end
end
