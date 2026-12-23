# frozen_string_literal: true

require "rails_helper"

RSpec.describe TimelineComparison do
  let(:universe) { create(:universe, :timeline, current_day: "2305-01-01") }
  let(:ana) { create(:character, universe:, name: "Ana Reyes", birth_date: "2270-01-01") }
  let(:bo) { create(:character, universe:, name: "Bo Lind", birth_date: "2272-06-15") }
  let(:extra) { create(:character, universe:, name: "Cy Moss", birth_date: "2260-01-01") }

  def event(name, start_date, end_date = nil, characters = [])
    create(:event, universe:, name:, start_date:, end_date:, characters:)
  end

  before do
    event("Ana's quest", "2290-01-01", "2293-06-30", [ana])
    event("Tourney", "2290-07-01", "2290-07-20", [ana])
    event("Ana alone", "2291-02-02", nil, [ana, extra])
    event("Bo's quest", "2292-03-01", "2295-12-31", [bo])
    event("Meeting", "2294-05-05", nil, [ana, bo])
    event("Ana's watch", "2295-12-31", "2297-01-01", [ana])
    event("Bo's last day", "2295-12-31", nil, [bo])
    event("Later", "2304-02-02", nil, [bo])
    event("Someone else", "2294-01-01", nil, [extra])
  end

  def compare(only_crossing: false)
    described_class.new(universe:, characters: [ana, bo], only_crossing:)
  end

  def rows(comparison = compare)
    comparison.rows
  end

  def label(row)
    row.event ? "#{row.kind} #{row.event.name}" : "#{row.kind} #{row.label}"
  end

  def index_of(list, kind, name)
    list.index { |row| row.kind == kind && row.event&.name == name }
  end

  it "has a lane per character, in the order given" do
    expect(compare.lanes.map(&:character)).to eq([ana, bo])
  end

  it "orders a day's rows start, then point, then end" do
    day = rows.select { |row| row.date == "2295-12-31" }

    expect(day.map { |row| label(row) })
      .to eq(["start Ana's watch", "point Bo's last day", "end Bo's quest"])
  end

  it "adds a year row for each year, and a gap row for each run of empty years" do
    headings = rows.reject(&:event).map { |row| label(row) }

    expect(headings).to eq(
      ["year 2270", "gap ⋯ 1 year without events", "year 2272", "gap ⋯ 17 years without events",
       "year 2290", "year 2291", "year 2292", "year 2293", "year 2294", "year 2295",
       "gap ⋯ 1 year without events", "year 2297", "gap ⋯ 6 years without events",
       "year 2304", "year 2305", "today Current Day"]
    )
  end

  it "includes each character's birth, and no event without them" do
    names = rows.filter_map { |row| row.event&.name }

    expect(names).to include("Ana Reyes is born", "Bo Lind is born")
    expect(names).not_to include("Someone else")
  end

  it "makes an event under 60 days one row" do
    tourney = rows.select { |row| row.event&.name == "Tourney" }

    expect(tourney.map(&:kind)).to eq([:point])
  end

  it "makes a longer event a start row and an end row, with a bar between them" do
    list = rows
    from = index_of(list, :start, "Ana's quest")
    to = index_of(list, :end, "Ana's quest")

    expect(list[from].cells.first.bar).to eq(:start)
    expect(list[(from + 1)..(to - 1)].map { |row| row.cells.first.bar }.uniq).to eq([:middle])
    expect(list[to].cells.first.bar).to eq(:end)
    expect(list[from].cells.last.bar).to be_nil
  end

  it "keeps the bar whole where a long event starts or ends inside another" do
    event("Ana's trial", "2290-09-01", "2290-12-31", [ana])
    list = rows
    bars = [:start, :end].map { |kind| list[index_of(list, kind, "Ana's trial")].cells.first.bar }

    expect(bars).to eq([:middle, :middle])
  end

  it "keeps the bar whole through long events that overlap in part, up to the last end" do
    event("Bo's voyage", "2295-10-01", "2296-06-01", [bo])
    list = rows

    expect(list[index_of(list, :start, "Bo's voyage")].cells.last.bar).to eq(:middle)
    expect(list[index_of(list, :end, "Bo's quest")].cells.last.bar).to eq(:middle)
    expect(list[index_of(list, :end, "Bo's voyage")].cells.last.bar).to eq(:end)
  end

  it "shades exactly the rows where different characters' events run together" do
    list = rows
    first = (index_of(list, :start, "Bo's quest")..index_of(list, :end, "Ana's quest")).to_a
    second = (index_of(list, :start, "Ana's watch")..index_of(list, :end, "Bo's quest")).to_a

    expect(list.each_index.select { |i| list[i].shaded }).to eq(first + second)
  end

  it "lists the overlaps, one-day events included, with each character's ages" do
    overlap = compare.overlaps.first

    expect(compare.overlaps.map { |found| [*found.events.map(&:name), found.start_date, found.end_date] }).to eq(
      [["Ana's quest", "Bo's quest", "2292-03-01", "2293-06-30"],
       ["Bo's quest", "Meeting", "2294-05-05", "2294-05-05"],
       ["Bo's quest", "Ana's watch", "2295-12-31", "2295-12-31"],
       ["Ana's watch", "Bo's last day", "2295-12-31", "2295-12-31"]]
    )
    expect(overlap).to have_attributes(start_date: "2292-03-01", end_date: "2293-06-30")
    expect(overlap.events.map(&:name)).to eq(["Ana's quest", "Bo's quest"])
    expect(overlap.ages).to eq(ana => "22–23", bo => "19–21")
  end

  it "counts one-day events on the same day, and none a day apart" do
    event("Ana's morning", "2300-01-01", nil, [ana])
    event("Bo's evening", "2300-01-01", nil, [bo])
    event("Bo's next day", "2300-01-02", nil, [bo])

    names = compare.overlaps.map { |found| found.events.map(&:name) }
    expect(names).to include(["Ana's morning", "Bo's evening"])
    expect(names.flatten).not_to include("Bo's next day")
  end

  it "leaves pairs of events with the same characters to the shared events" do
    event("Long voyage", "2298-01-01", "2299-01-01", [ana, bo])
    event("Storm", "2298-06-01", nil, [ana, bo])

    expect(compare.overlaps.map { |found| found.events.map(&:name) }).not_to include(["Long voyage", "Storm"])
    expect(compare.shared.map { |found| found.events.sole.name }).to eq(["Meeting", "Long voyage", "Storm"])
  end

  it "lists shared events with the ages of the chosen characters in them" do
    expect(compare.shared.sole).to have_attributes(start_date: "2294-05-05", end_date: "2294-05-05",
                                                   ages: { ana => "24", bo => "21" })
  end

  it "ends a life line at a death row, last on its day" do
    ana.update!(death_date: "2300-03-03")
    event("Funeral feast", "2300-03-03", nil, [ana, bo])
    list = rows
    died = index_of(list, :point, "Ana Reyes dies")

    expect(list[died - 1].event.name).to eq("Funeral feast")
    expect(list[died].cells.first).to have_attributes(life: :ends, dot: "30")
    expect(list[died + 1].cells.first.life).to be_nil
    expect(list[died + 1].cells.last.life).to eq(:full)
  end

  it "takes someone out of an event that outlasts them" do
    ana.update!(death_date: "2296-06-01")
    event("Bo's errand", "2296-08-01", nil, [bo])
    list = rows
    died = index_of(list, :point, "Ana Reyes dies")

    expect(list[died].cells.first.bar).to eq(:end)
    expect(list[index_of(list, :end, "Ana's watch")].cells.first).to have_attributes(bar: nil, dot: nil)
    expect(compare.overlaps.flat_map { |found| found.events.map(&:name) }).not_to include("Bo's errand")
  end

  it "keeps deaths where they cross" do
    ana.update!(death_date: "2300-03-03")

    expect(rows(compare(only_crossing: true)).filter_map { |row| row.event&.name }).to include("Ana Reyes dies")
  end

  it "puts each character's age in their dot, and nothing in a birth dot" do
    meeting = rows.find { |row| row.event&.name == "Meeting" }
    birth = rows.find { |row| row.event&.name == "Bo Lind is born" }

    expect(meeting.cells.map(&:dot)).to eq(["24", "21"])
    expect(birth.cells.map(&:dot)).to eq([nil, ""])
  end

  it "joins the lanes of a shared event" do
    meeting = rows.find { |row| row.event&.name == "Meeting" }

    expect(meeting.link).to eq(0..1)
    expect(rows.find { |row| row.event&.name == "Ana alone" }.link).to be_nil
  end

  it "draws each life line from the birth row down" do
    list = rows
    born = index_of(list, :point, "Bo Lind is born")

    expect(list[born - 1].cells.last.life).to be_nil
    expect(list[born].cells.last.life).to eq(:begins)
    expect(list[born + 1].cells.last.life).to eq(:full)
  end

  it "keeps only shared and overlapping events and births where they cross" do
    names = rows(compare(only_crossing: true)).filter_map { |row| row.event&.name }.uniq

    expect(names).to contain_exactly("Ana Reyes is born", "Bo Lind is born", "Ana's quest", "Bo's quest",
                                     "Meeting", "Ana's watch", "Bo's last day")
  end

  it "notes who else was at an event" do
    alone = rows.find { |row| row.event&.name == "Ana alone" }

    expect(alone.event.others).to eq(["Cy Moss"])
  end
end
