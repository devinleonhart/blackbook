# frozen_string_literal: true

# Lays out chosen characters' events side by side, one lane per character, as the approved compare mock-up does.
# Rows run in date order: a heading per year, a strip per run of years without events, one row per event (two,
# a start and an end, for one lasting 60 days or more), each character's birth, and the Current Day.
class TimelineComparison
  LONG_DAYS = 60
  KIND_ORDER = { start: 0, point: 1, end: 2, today: 3 }.freeze

  Lane = Data.define(:character, :index)
  # An event as the comparison sees it: `characters` are the chosen ones in it, `others` the rest by name.
  Item = Data.define(:id, :name, :start_date, :end_date, :characters, :others, :birth) do
    def ranged? = !end_date.nil?
    def long? = ranged? && CalendarDate.days_between(start_date, end_date) >= LONG_DAYS
  end
  # life: nil, :begins or :full. bar: nil, :start, :middle or :end. dot: nil, or the age as text ("" at birth).
  Cell = Data.define(:life, :bar, :dot)
  Row = Data.define(:kind, :date, :label, :event, :cells, :link, :shaded)
  Overlap = Data.define(:events, :start_date, :end_date, :ages)

  attr_reader :lanes

  def initialize(universe:, characters:, only_crossing: false)
    @universe = universe
    @lanes = characters.select(&:birth_date).each_with_index.map { |character, index| Lane.new(character:, index:) }
    @only_crossing = only_crossing
  end

  def overlaps
    @overlaps ||= find_overlaps
  end

  def rows
    @rows ||= build_rows
  end

  private

  def characters
    @lanes.map(&:character)
  end

  def items
    @items ||= events + births
  end

  def events
    chosen = characters.index_by(&:id)
    @universe.events.chronological.with_character(characters).includes(:characters).map do |event|
      inside, outside = event.characters.sort_by(&:name).partition { |character| chosen.key?(character.id) }
      Item.new(id: event.id, name: event.name, start_date: event.start_date, end_date: event.end_date,
               characters: characters & inside, others: outside.map(&:name), birth: false)
    end
  end

  def births
    characters.map do |character|
      Item.new(id: "born-#{character.id}", name: "#{character.name} is born", start_date: character.birth_date,
               end_date: nil, characters: [character], others: [], birth: true)
    end
  end

  # Pairs of events that last, have different characters between them, and share at least a day.
  def find_overlaps
    items.select(&:ranged?).combination(2).filter_map do |first, second|
      people = first.characters | second.characters
      next if people.size < 2

      from = [first.start_date, second.start_date].max
      to = [first.end_date, second.end_date].min
      next if from > to

      ages = characters.select { |c| people.include?(c) }.index_with { |c| AgeCalculator.range(c.birth_date, from, to) }
      Overlap.new(events: [first, second], start_date: from, end_date: to, ages:)
    end
  end

  def shown
    return items unless @only_crossing

    crossing = overlaps.flat_map { |overlap| overlap.events.map(&:id) }.to_set
    items.select { |item| item.birth || item.characters.size > 1 || crossing.include?(item.id) }
  end

  def placed
    entries = shown.flat_map do |item|
      if item.long? then [[:start, item, item.start_date], [:end, item, item.end_date]]
      else [[:point, item, item.start_date]]
      end
    end
    entries << [:today, nil, @universe.current_day] if @universe.current_day
    entries.each_with_index.sort_by { |(kind, _, date), seq| [date, KIND_ORDER.fetch(kind), seq] }.map(&:first)
  end

  def build_rows
    skeleton = headed(placed)
    position = {}
    skeleton.each_with_index { |(kind, item, _), index| position[[kind, item.id]] = index if item }
    bars = long_spans(position)

    skeleton.each_with_index.map do |entry, index|
      kind, item, date, label = entry
      cells, active = lane_cells(entry, index, position, bars)
      Row.new(kind:, date:, label:, event: item, cells:, link: link(item), shaded: crossing?(active))
    end
  end

  # Adds the year and gap rows between the placed entries.
  def headed(entries)
    previous = nil
    entries.each_with_object([]) do |(kind, item, date), rows|
      year = date[0, 4].to_i
      if previous && year - previous > 1
        empty = year - previous - 1
        rows << [:gap, nil, nil, "⋯ #{empty} #{empty == 1 ? 'year' : 'years'} without events"]
      end
      rows << [:year, nil, nil, year.to_s] if year != previous
      rows << [kind, item, date, kind == :today ? "Current Day" : nil]
      previous = year
    end
  end

  # [character, item, first row, last row] for each lane's long events.
  def long_spans(position)
    shown.select(&:long?).flat_map do |item|
      item.characters.map { |c| [c, item, position.fetch([:start, item.id]), position.fetch([:end, item.id])] }
    end
  end

  def lane_cells(entry, index, position, bars)
    kind, item, date = entry
    active = []
    cells = characters.map do |character|
      Cell.new(life: life(character, index, position), bar: bar(character, index, bars, active),
               dot: dot(kind, item, date, character))
    end
    [cells, active]
  end

  def life(character, index, position)
    born = position[[:point, "born-#{character.id}"]]
    return if born.nil? || index < born

    index == born ? :begins : :full
  end

  # The lane's bar on this row, if one of its long events runs through it. Records the events running here.
  def bar(character, index, bars, active)
    bars.reduce(nil) do |found, (owner, item, first, last)|
      next found unless owner == character && index.between?(first, last)

      active << [character.id, item.id]
      if index == first then :start
      elsif index == last then :end
      else :middle
      end
    end
  end

  def dot(kind, item, date, character)
    return if item.nil? || item.characters.exclude?(character)
    return "" if item.birth

    AgeCalculator.years(character.birth_date, kind == :end ? item.end_date : date).to_s
  end

  def link(item)
    return if item.nil? || item.characters.size < 2

    lanes = item.characters.map { |character| characters.index(character) }
    lanes.min..lanes.max
  end

  def crossing?(active)
    active.map(&:first).uniq.size > 1 && active.map(&:last).uniq.size > 1
  end
end
