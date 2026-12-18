# frozen_string_literal: true

# == Schema Information
#
# Table name: universes
#
#  id          :bigint           not null, primary key
#  current_day :string(10)
#  name        :citext           not null
#  timeline    :boolean          default(FALSE), not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  owner_id    :bigint           not null
#
# Indexes
#
#  index_universes_on_name_and_owner_id  (name,owner_id) UNIQUE
#  index_universes_on_owner_id           (owner_id)
#
# Foreign Keys
#
#  fk_rails_...  (owner_id => users.id)
#
require "rails_helper"

RSpec.describe Universe, type: :model do
  subject(:universe) { build(:universe, owner: owner) }

  let(:owner) { create(:user) }

  describe "associations" do
    it { is_expected.to belong_to(:owner).class_name("User").inverse_of(:owned_universes) }
    it { is_expected.to have_many(:collaborations).inverse_of(:universe).dependent(:destroy) }
    it { is_expected.to have_many(:collaborators).through(:collaborations).source(:user) }
    it { is_expected.to have_many(:characters).inverse_of(:universe).dependent(:destroy) }
    it { is_expected.to have_many(:images).inverse_of(:universe).dependent(:destroy) }
    it { is_expected.to have_many(:events).inverse_of(:universe).dependent(:destroy) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }

    it "enforces case-insensitive uniqueness of name scoped to owner" do
      create(:universe, owner: owner, name: "My Universe")
      dupe = build(:universe, owner: owner, name: "my universe")
      expect(dupe).not_to be_valid
      expect(dupe.errors[:name]).to be_present
    end
  end

  describe "#visible_to_user?" do
    it "returns true for the owner" do
      expect(universe.visible_to_user?(owner)).to be(true)
    end

    it "returns true for a collaborator" do
      collaborator = create(:user)
      universe.save!
      create(:collaboration, universe: universe, user: collaborator)

      expect(universe.visible_to_user?(collaborator)).to be(true)
    end

    it "returns false for a stranger" do
      stranger = create(:user)
      universe.save!

      expect(universe.visible_to_user?(stranger)).to be(false)
    end

    it "returns false for a nil user" do
      expect(universe.visible_to_user?(nil)).to be(false)
    end
  end

  describe "timeline" do
    it "is off by default" do
      expect(described_class.new.timeline).to be(false)
    end

    it "requires a Current Day when on" do
      universe.timeline = true

      expect(universe).not_to be_valid
      expect(universe.errors[:current_day]).to include("can't be blank")
    end

    it "accepts a valid Current Day" do
      universe.assign_attributes(timeline: true, current_day: "2300-09-25")
      expect(universe).to be_valid
    end

    it "refuses a Current Day that does not exist" do
      universe.assign_attributes(timeline: true, current_day: "2299-02-29")

      expect(universe).not_to be_valid
      expect(universe.errors[:current_day]).to include("must be a real date written YYYY-MM-DD")
    end
  end
end
