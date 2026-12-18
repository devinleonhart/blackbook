# frozen_string_literal: true

require "rails_helper"

RSpec.describe ChroniclerImport do
  let(:universe) { create(:universe, name: "Knighthood") }
  let(:export) { JSON.parse(file_fixture("chronicler_export.json").read) }
  let(:mapping) { { "Cora Fenn" => "Cora & Dain Fenn", "Dain Hollow" => nil } }

  let!(:ada) { create(:character, universe:, name: "ada brightwater") }
  let!(:bram) { create(:character, universe:, name: 'Bram "Ironhand" Vale') }
  let!(:cora) { create(:character, universe:, name: "Cora & Dain Fenn") }

  def import(**)
    described_class.new(universe:, export:, mapping:, **).call
  end

  def row_counts
    [Character, Event, EventCharacter, Trait, Universe].to_h { |model| [model.name, model.count] }
                                                       .merge("dated" => Character.where.not(birth_date: nil).count)
  end

  it "matches by name ignoring case, and with curly quotes folded" do
    import

    expect(ada.reload.birth_date).to eq("2270-04-01")
    expect(bram.reload).to have_attributes(birth_date: "2268-11-20", death_date: "2299-01-05")
  end

  it "matches a mapped name, and creates a character for a null mapping" do
    expect { import }.to change(Character, :count).by(1)

    expect(cora.reload.birth_date).to eq("2272-02-29")
    expect(universe.characters.find_by(name: "Dain Hollow"))
      .to have_attributes(birth_date: "1340-02-29", death_date: "1399-06-30")
  end

  it "creates the events with their characters, years before 1582 included" do
    import

    expect(universe.events.chronological.map(&:name)).to eq(["The Long Winter", "Ada's quest", "Bram falls"])
    expect(universe.events.find_by(name: "Ada's quest"))
      .to have_attributes(start_date: "2290-03-01", end_date: "2292-08-15")
    expect(universe.events.find_by(name: "Ada's quest").characters).to contain_exactly(ada, cora)
  end

  it "turns group memberships into traits" do
    import

    expect(ada.traits.pluck(:name)).to contain_exactly("nomad cell", "third watch")
    expect(cora.traits.pluck(:name)).to contain_exactly("nomad cell")
  end

  it "keeps a trait the character already has" do
    create(:trait, character: ada, name: "nomad cell")

    expect { import }.to change(Trait, :count).by(2)
  end

  it "sets the timeline and Current Day from the Current Day event instead of making it an event" do
    import

    expect(universe.reload).to have_attributes(timeline: true, current_day: "2300-09-25")
    expect(universe.events.where(name: "Current Day")).to be_empty
  end

  it "reports what it did" do
    result = import

    expect(result).to have_attributes(matched: 3, created: ["Dain Hollow"], events: 3, links: 4, traits: 3,
                                      current_day: "2300-09-25", unmatched: [])
  end

  describe "a dry run" do
    it "writes nothing" do
      expect { import(dry_run: true) }.not_to(change { row_counts })
      expect(universe.reload.timeline).to be(false)
    end

    it "lists the names it could not match" do
      result = described_class.new(universe:, export:, mapping: {}, dry_run: true).call

      expect(result.unmatched).to eq(["Cora Fenn", "Dain Hollow"])
    end
  end

  describe "refusals" do
    it "stops a real run on an unmatched name without a mapping, listing it, and writes nothing" do
      expect { described_class.new(universe:, export:, mapping: { "Dain Hollow" => nil }).call }
        .to raise_error(ChroniclerImport::Refused, "No match or mapping for: Cora Fenn")
      expect(Character.where.not(birth_date: nil)).to be_empty
    end

    it "refuses a mapping to a character the universe does not have" do
      expect { described_class.new(universe:, export:, mapping: mapping.merge("Cora Fenn" => "Nobody")).call }
        .to raise_error(ChroniclerImport::Refused, "Cora Fenn is mapped to Nobody, who is not in Knighthood")
    end

    it "refuses two Chronicler characters on one Blackbook character" do
      shared = mapping.merge("Dain Hollow" => "Cora & Dain Fenn")

      expect { described_class.new(universe:, export:, mapping: shared).call }
        .to raise_error(ChroniclerImport::Refused, "Cora Fenn and Dain Hollow both map to Cora & Dain Fenn")
    end

    it "refuses a second run" do
      import

      expect { import }.to raise_error(ChroniclerImport::Refused, "Knighthood already has events")
    end
  end
end
