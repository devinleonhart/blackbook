# frozen_string_literal: true

require "rails_helper"

# == Schema Information
#
# Table name: events
#
#  id          :bigint           not null, primary key
#  end_date    :string(10)
#  name        :string           not null
#  start_date  :string(10)       not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  universe_id :bigint           not null
#
# Indexes
#
#  index_events_on_universe_id_and_start_date  (universe_id,start_date)
#
# Foreign Keys
#
#  fk_rails_...  (universe_id => universes.id)
#
RSpec.describe Event, type: :model do
  let(:universe) { create(:universe, :timeline) }
  let(:max) { create(:character, universe:, name: "Maximilian Lionheart", birth_date: "2276-01-14") }

  def event(**attributes)
    build(:event, universe:, name: "Quest", start_date: "2294-06-10", **attributes)
  end

  describe "associations" do
    subject { described_class.new }

    it { is_expected.to belong_to(:universe).inverse_of(:events) }
    it { is_expected.to have_many(:event_characters).inverse_of(:event).dependent(:delete_all) }
    it { is_expected.to have_many(:characters).through(:event_characters) }
  end

  it "accepts a dated event with living characters" do
    expect(event(end_date: "2296-07-12", characters: [max])).to be_valid
  end

  it "requires a name and a start date" do
    record = event(name: " ", start_date: "")

    expect(record).not_to be_valid
    expect(record.errors[:name]).to include("can't be blank")
    expect(record.errors[:start_date]).to include("can't be blank")
  end

  it "refuses a date that does not exist" do
    record = event(start_date: "2299-02-29", end_date: "2300-13-01")

    expect(record).not_to be_valid
    expect(record.errors[:start_date]).to include("must be a real date written YYYY-MM-DD")
    expect(record.errors[:end_date]).to include("must be a real date written YYYY-MM-DD")
  end

  it "refuses an end before its start" do
    record = event(end_date: "2294-06-09")

    expect(record).not_to be_valid
    expect(record.errors[:end_date]).to include("can't be before the start date")
  end

  it "accepts a one-day event with the end on the start" do
    expect(event(end_date: "2294-06-10")).to be_valid
  end

  it "refuses a universe without the timeline" do
    record = event
    record.universe = create(:universe)

    expect(record).not_to be_valid
    expect(record.errors[:universe]).to include("needs the timeline")
  end

  it "is found by part of its name" do
    record = event(name: "100% Quest")
    record.save!

    expect(described_class.named("0% q")).to contain_exactly(record)
    expect(described_class.named("0_ q")).to be_empty
  end

  describe "the alive rule" do
    it "refuses a character born after the event ends" do
      unborn = create(:character, universe:, name: "Sophie Cruz", birth_date: "2280-01-01")
      record = event(start_date: "2279-12-01", end_date: "2279-12-31", characters: [unborn])

      expect(record).not_to be_valid
      expect(record.errors.full_messages)
        .to include("Characters must have been born: Sophie Cruz was born 2280-01-01, and the event ends 2279-12-31")
    end

    it "accepts a character born on the event's last day" do
      born = create(:character, universe:, birth_date: "2279-12-31")
      expect(event(start_date: "2279-12-01", end_date: "2279-12-31", characters: [born])).to be_valid
    end

    it "refuses a character who died before the event starts" do
      dead = create(:character, universe:, name: "Old Knight", birth_date: "2250-01-01", death_date: "2290-01-01")
      record = event(start_date: "2290-01-02", characters: [dead])

      expect(record).not_to be_valid
      expect(record.errors.full_messages)
        .to include("Characters must be alive: Old Knight died 2290-01-01, and the event starts 2290-01-02")
    end

    it "accepts a character who died on the event's first day" do
      dead = create(:character, universe:, birth_date: "2250-01-01", death_date: "2290-01-02")
      expect(event(start_date: "2290-01-02", characters: [dead])).to be_valid
    end

    it "refuses a character without a birth date" do
      undated = create(:character, universe:, name: "Nameless Squire")
      record = event(characters: [undated])

      expect(record).not_to be_valid
      expect(record.errors.full_messages).to include("Characters must have a birth date: Nameless Squire has none")
    end

    it "refuses a character from another universe" do
      stranger = create(:character, universe: create(:universe, :timeline), name: "Visitor", birth_date: "2270-01-01")
      record = event(characters: [stranger])

      expect(record).not_to be_valid
      expect(record.errors.full_messages).to include("Characters must be in this universe: Visitor is not")
    end

    it "rechecks the characters when a date changes" do
      record = event(characters: [max])
      record.save!

      expect(record.update(start_date: "2270-01-01", end_date: "2270-12-31")).to be(false)
      expect(record.errors.full_messages.join).to include("Maximilian Lionheart was born 2276-01-14")
    end

    it "keeps the old characters when a change of characters is refused" do
      record = event(characters: [max])
      record.save!
      undated = create(:character, universe:, name: "Nameless Squire")

      expect(record.update(character_ids: [max.id, undated.id])).to be(false)
      expect(record.reload.characters).to contain_exactly(max)
    end

    it "does not recheck when neither the dates nor the characters change" do
      record = event(characters: [max])
      record.save!
      max.update_columns(birth_date: "2299-01-01") # rubocop:disable Rails/SkipsModelValidations

      expect(record.reload.update(name: "Renamed quest")).to be(true)
    end
  end

  it "removes its character links, not its characters, when deleted" do
    record = event(characters: [max])
    record.save!

    expect { record.destroy! }.to change(EventCharacter, :count).by(-1)
    expect(max.reload).to be_persisted
  end
end
