# frozen_string_literal: true

# == Schema Information
#
# Table name: characters
#
#  id          :bigint           not null, primary key
#  birth_date  :string(10)
#  death_date  :string(10)
#  name        :citext           not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  universe_id :bigint           not null
#
# Indexes
#
#  index_characters_on_name_and_universe_id  (name,universe_id) UNIQUE
#  index_characters_on_universe_id           (universe_id)
#
# Foreign Keys
#
#  fk_rails_...  (universe_id => universes.id)
#
require "rails_helper"

RSpec.describe Character, type: :model do
  subject(:character) { build(:character) }

  describe "associations" do
    it { is_expected.to belong_to(:universe).inverse_of(:characters) }
    it { is_expected.to have_many(:appearances).inverse_of(:character).dependent(:destroy) }
    it { is_expected.to have_many(:traits).inverse_of(:character).dependent(:destroy) }
    it { is_expected.to have_many(:event_characters).inverse_of(:character).dependent(:delete_all) }
    it { is_expected.to have_many(:events).through(:event_characters) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }

    it "enforces case-insensitive uniqueness of name scoped to universe" do
      universe = create(:universe)
      create(:character, universe: universe, name: "Sora")

      dupe = build(:character, universe: universe, name: "sora")
      expect(dupe).not_to be_valid
      expect(dupe.errors[:name]).to be_present
    end
  end

  describe "timeline dates" do
    let(:timeline) { create(:universe, timeline: true, current_day: "2300-09-25") }

    it "accepts birth and death dates in a timeline universe, years before 1582 included" do
      character = build(:character, universe: timeline, birth_date: "1340-02-29", death_date: "1399-01-01")
      expect(character).to be_valid
    end

    it "accepts a character with no dates" do
      expect(build(:character, universe: timeline)).to be_valid
    end

    it "refuses a date that does not exist" do
      character = build(:character, universe: timeline, birth_date: "2299-02-29", death_date: "2300-13-01")

      expect(character).not_to be_valid
      expect(character.errors[:birth_date]).to include("must be a real date written YYYY-MM-DD")
      expect(character.errors[:death_date]).to include("must be a real date written YYYY-MM-DD")
    end

    it "refuses a death before the birth" do
      character = build(:character, universe: timeline, birth_date: "2270-05-10", death_date: "2270-05-09")

      expect(character).not_to be_valid
      expect(character.errors[:death_date]).to include("can't be before the birth date")
    end

    it "accepts a death on the day of birth" do
      expect(build(:character, universe: timeline, birth_date: "2270-05-10", death_date: "2270-05-10")).to be_valid
    end

    it "refuses dates in a universe without the timeline" do
      character = build(:character, birth_date: "2270-05-10", death_date: "2300-01-01")

      expect(character).not_to be_valid
      expect(character.errors[:birth_date]).to include("needs a universe with the timeline")
      expect(character.errors[:death_date]).to include("needs a universe with the timeline")
    end

    it "still saves other changes after the timeline is turned off" do
      character = create(:character, universe: timeline, birth_date: "2270-05-10")
      timeline.update!(timeline: false)

      expect(character.reload.update(name: "Renamed")).to be(true)
    end

    describe "with events" do
      let(:knight) { create(:character, universe: timeline, birth_date: "2270-05-10") }

      before do
        create(:event, universe: timeline, name: "Quest", start_date: "2290-01-01", end_date: "2292-01-01",
                       characters: [knight])
        create(:event, universe: timeline, name: "Tourney", start_date: "2295-06-01", characters: [knight])
      end

      def refusal(**dates)
        expect(knight.update(dates)).to be(false)
        knight.errors.full_messages.sole
      end

      it "refuses to remove the birth date, naming the events" do
        expect(refusal(birth_date: "")).to eq("Birth date is needed by events: Quest, Tourney")
      end

      it "refuses a birth after an event's last day" do
        expect(refusal(birth_date: "2292-01-02")).to eq("Birth date is after events end: Quest (2292-01-01)")
      end

      it "refuses a death before an event's first day" do
        expect(refusal(death_date: "2295-05-31")).to eq("Death date is before events start: Tourney (2295-06-01)")
      end

      it "names three events and counts the rest" do
        3.times do |n|
          create(:event, universe: timeline, name: "Feast #{n}", start_date: "2296-01-0#{n + 1}", characters: [knight])
        end

        expect(refusal(birth_date: nil)).to eq("Birth date is needed by events: Quest, Tourney, Feast 0 and 2 more")
      end

      it "accepts dates that leave them alive for some of each event" do
        expect(knight.update(birth_date: "2292-01-01", death_date: "2295-06-01")).to be(true)
      end

      it "still saves other changes when a date already contradicts an event" do
        knight.update_columns(birth_date: nil) # rubocop:disable Rails/SkipsModelValidations

        expect(knight.update(name: "Renamed")).to be(true)
      end
    end
  end
end
