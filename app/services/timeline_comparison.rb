# frozen_string_literal: true

# Lays out chosen characters' events side by side, one lane per character, as the approved compare mock-up does.
# Rows run in date order: a heading per year, a strip per run of years without events, one row per event (two,
# a start and an end, for one lasting 60 days or more), each character's birth and death, and the Current Day.
class TimelineComparison
  MAX_CHARACTERS = 50
  LONG_DAYS = 60
  # The order of rows within a day.
  DAY_ORDER = [:birth, :start, :point, :end, :death, :today].freeze

  Lane = Data.define(:character, :index)
  # An event as the comparison sees it: `characters` are the chosen ones in it, `others` the rest by name.
  # milestone: nil for an event, or :birth or :death.
  Item = Data.define(:id, :name, :start_date, :end_date, :characters, :others, :milestone) do
    def last_day = end_date || start_date
    def ranged? = !end_date.nil?
    def long? = ranged? && CalendarDate.days_between(start_date, end_date) >= LONG_DAYS
  end
  # life: nil, :begins, :full or :ends. bar: nil, :start, :middle or :end. dot: nil, or the age as text ("" at birth).
  Cell = Data.define(:life, :bar, :dot)
  Row = Data.define(:kind, :date, :label, :event, :cells, :link, :shaded)
  # One event that chosen characters share, or two events that overlap, with the ages of those there.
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

  # Events with two or more of the chosen characters.
  def shared
    @shared ||= events.select { |item| item.characters.size > 1 }.map do |item|
      overlap([item], item.characters, item.start_date, item.last_day)
    end
  end

  def rows
    @rows ||= build_rows
  end

  private

  def characters
    @lanes.map(&:character)
  end

  def items
    @items ||= events + milestones
  end

  def events
    @events ||= load_events
  end

  def load_events
    chosen = characters.index_by(&:id)
    @universe.events.chronological.with_character(characters).includes(:characters).map do |event|
      inside, outside = event.characters.sort_by(&:name).partition { |character| chosen.key?(character.id) }
      Item.new(id: event.id, name: event.name, start_date: event.start_date, end_date: event.end_date,
               characters: characters & inside, others: outside.map(&:name), milestone: nil)
    end
  end

  def milestones
    characters.flat_map do |character|
      name = character.name
      [milestone(character, :birth, "#{name} is born", character.birth_date),
       (milestone(character, :death, "#{name} dies", character.death_date) if character.death_date)].compact
    end
  end

  def milestone(character, kind, name, date)
    Item.new(id: "#{kind}-#{character.id}", name:, start_date: date, end_date: nil, characters: [character],
             others: [], milestone: kind)
  end

  # Pairs of events that share at least a day, with different characters alive in each on it. A one-day event
  # counts. Pairs with the same characters are left to `shared`.
  def find_overlaps
    events.combination(2).filter_map { |first, second| overlap_between(first, second) }
          .sort_by.with_index { |overlap, index| [overlap.start_date, index] }
  end

  def overlap_between(first, second)
    from = [first.start_date, second.start_date].max
    to = [first.last_day, second.last_day].min
    return if from > to

    groups = [first, second].map { |item| item.characters.select { |character| alive?(character, from, to) } }
    overlap([first, second], groups.flatten, from, to) unless groups.any?(&:empty?) || groups.uniq.one?
  end

  def overlap(events, people, from, to)
    ages = characters.select { |character| people.include?(character) }
                     .index_with { |character| character.age_during(from, to) }
    Overlap.new(events:, start_date: from, end_date: to, ages:)
  end

  def alive?(character, from, to)
    character.lifespan.problem_during(from, to).nil?
  end

  def shown
    return items unless @only_crossing

    crossing = overlaps.flat_map { |overlap| overlap.events.map(&:id) }.to_set
    items.select { |item| item.milestone || item.characters.size > 1 || crossing.include?(item.id) }
  end

  def placed
    entries = shown.flat_map do |item|
      if item.long? then [[:start, item, item.start_date], [:end, item, item.end_date]]
      else [[:point, item, item.start_date]]
      end
    end
    entries << [:today, nil, @universe.current_day] if @universe.current_day
    entries.sort_by.with_index { |entry, index| [entry.last, day_order(entry), index] }
  end

  def day_order(entry)
    kind, item = entry
    DAY_ORDER.index(item&.milestone || kind)
  end

  def build_rows
    skeleton = headed(placed)
    position = {}
    skeleton.each_with_index { |(kind, item, _), index| position[[kind, item.id]] = index if item }
    bars = long_spans(position)

    skeleton.each_with_index.map do |entry, index|
      kind, item, date, label = entry
      cells, active = lane_cells(entry, index, position, bars)
      Row.new(kind:, date:, label:, event: item, cells:, link: link(entry), shaded: crossing?(active))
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

  # [character, item, first row, last row] for each lane's long events, within the character's life.
  def long_spans(position)
    shown.select(&:long?).flat_map do |item|
      item.characters.map do |character|
        born, died = life_rows(character, position)
        [character, item, [position.fetch([:start, item.id]), born].max,
         [position.fetch([:end, item.id]), died].compact.min]
      end
    end
  end

  def lane_cells(entry, index, position, bars)
    active = []
    cells = characters.map do |character|
      Cell.new(life: life(character, index, position), bar: bar(character, index, bars, active),
               dot: dot(entry, character))
    end
    [cells, active]
  end

  def life(character, index, position)
    born, died = life_rows(character, position)
    return if index < born || (died && index > died)

    case index
    when born then :begins
    when died then :ends
    else :full
    end
  end

  # The rows of a character's birth and death; the second is nil for the living.
  def life_rows(character, position)
    [position.fetch([:point, "birth-#{character.id}"]), position[[:point, "death-#{character.id}"]]]
  end

  # The lane's bar on this row, if its long events run through it. Records the events running here.
  def bar(character, index, bars, active)
    running = bars.select { |owner, _, first, last| owner == character && index.between?(first, last) }
    active.concat(running.map { |_, item, *| [character.id, item.id] })
    bar_shape(index, running.map { |*, first, last| [first, last] })
  end

  # Half a row where every event starts or every event ends, and otherwise whole, so that an event inside another
  # leaves no break.
  def bar_shape(index, spans)
    if spans.empty? then nil
    elsif spans.all? { |first, _| first == index } then :start
    elsif spans.all? { |_, last| last == index } then :end
    else :middle
    end
  end

  def dot(entry, character)
    _, item, date = entry
    return unless there(entry).include?(character)
    return "" if item.milestone == :birth

    character.age_during(date)
  end

  # The chosen characters at an entry: those alive on the day of a start or end, or during a one-row event.
  def there(entry)
    kind, item, date = entry
    return [] if item.nil?

    item.characters.select { |character| alive?(character, date, kind == :point ? item.last_day : date) }
  end

  def link(entry)
    lanes = there(entry).map { |character| characters.index(character) }
    lanes.min..lanes.max if lanes.size > 1
  end

  def crossing?(active)
    active.map(&:first).uniq.size > 1 && active.map(&:last).uniq.size > 1
  end
end
