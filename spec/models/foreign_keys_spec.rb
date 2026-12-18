# frozen_string_literal: true

require "rails_helper"

# Rows deleted without their models' callbacks, as SQL or a console might.
RSpec.describe "Foreign keys", type: :model do
  it "removes an image's appearances with it" do
    appearance = create(:appearance)

    Image.where(id: appearance.image_id).delete_all

    expect(Appearance.exists?(appearance.id)).to be(false)
  end

  it "removes a character's appearances with it" do
    appearance = create(:appearance)

    Character.where(id: appearance.character_id).delete_all

    expect(Appearance.exists?(appearance.id)).to be(false)
  end

  it "removes a universe's collaborations with it" do
    collaboration = create(:collaboration)

    Universe.where(id: collaboration.universe_id).delete_all

    expect(Collaboration.exists?(collaboration.id)).to be(false)
  end

  it "removes a user's collaborations with them" do
    collaboration = create(:collaboration)

    User.where(id: collaboration.user_id).delete_all

    expect(Collaboration.exists?(collaboration.id)).to be(false)
  end

  it "refuses to delete a universe that still has images" do
    image = create(:image)

    expect { Universe.where(id: image.universe_id).delete_all }.to raise_error(ActiveRecord::InvalidForeignKey)
  end
end
