# frozen_string_literal: true

require "rails_helper"

# Expected texts are Chronicler's own (its spec/requests/api/summary_spec.rb), so the format carries over unchanged.
RSpec.describe CharacterSummary do
  let(:universe) { create(:universe, :timeline, current_day: "0460-01-01") }
  let!(:aria) { create(:character, universe:, name: "Aria", birth_date: "0400-03-15") }
  let!(:bran) { create(:character, universe:, name: "Bran", birth_date: "0410-05-01", death_date: "0470-01-01") }
  let!(:cora) { create(:character, universe:, name: "Cora", birth_date: "0420-01-01") }

  def summary(*characters)
    described_class.new(universe, characters.map(&:id)).to_text
  end

  it "summarizes one character" do
    create(:event, universe:, name: "War", start_date: "0450-01-01", end_date: "0452-12-31",
                   characters: [cora, aria, bran])
    create(:event, universe:, name: "Alone", start_date: "0440-03-15", characters: [aria])

    expect(summary(aria)).to eq(<<~TEXT)
      CHARACTER SUMMARY: Aria
      Born: 0400-03-15  |  Living

      Events:

      1. Alone  [0440-03-15]
         Age: 40  |  Also present: none

      2. War  [0450-01-01 – 0452-12-31]
         Age: 49–52  |  Also present: Bran (age 39–42), Cora (age 30–32)
    TEXT
  end

  it "stops ages at death" do
    create(:event, universe:, name: "Long war", start_date: "0469-01-01", end_date: "0480-01-01", characters: [bran])

    expect(summary(bran)).to include("Age: 58–59  |")
  end

  it "summarizes several characters" do
    create(:event, universe:, name: "War", start_date: "0450-01-01", characters: [aria, bran, cora])

    expect(summary(bran, aria)).to eq(<<~TEXT)
      SUMMARY: Aria, Bran
      Generated: #{Time.now.utc.to_date.iso8601}

      Characters:
        Aria                    Born: 0400-03-15  |  Living
        Bran                    Born: 0410-05-01  |  Died: 0470-01-01

      Events involving any selected character (chronological):

      1. War  [0450-01-01]
         Selected present:  Aria (age 49), Bran (age 39)
         Others present:    Cora (age 30)
    TEXT
  end

  it "says when there are no events" do
    expect(summary(bran)).to eq(<<~TEXT)
      CHARACTER SUMMARY: Bran
      Born: 0410-05-01  |  Died: 0470-01-01

      Events:

        (no events found)
    TEXT
  end

  it "orders tied events by id" do
    create(:event, universe:, name: "First", start_date: "0450-01-01", characters: [aria])
    create(:event, universe:, name: "Second", start_date: "0450-01-01", characters: [aria])

    expect(summary(aria)).to match(/1\. First.*2\. Second/m)
  end

  it "takes only the universe's characters and events" do
    other = create(:universe, :timeline)
    stranger = create(:character, universe: other, name: "Stranger", birth_date: "0400-01-01")

    expect(described_class.new(universe, [stranger.id, aria.id]).characters).to eq([aria])
  end
end
