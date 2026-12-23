# frozen_string_literal: true

module BlackbookMcp
  # Dates and events of universes that keep a timeline. Dates are YYYY-MM-DD in the proleptic Gregorian calendar.
  module TimelineTools
    extend ToolSet

    def self.date = { type: "string", pattern: '^\d{4}-\d{2}-\d{2}$' }
    def self.optional_date = { type: %w[string null], pattern: '^\d{4}-\d{2}-\d{2}$' }

    def self.ids
      { type: "array", items: { type: "integer", minimum: 1 }, minItems: 1,
        maxItems: TimelineComparison::MAX_CHARACTERS }
    end

    # Events that share a day with the period; either end may be open.
    def self.within(scope, from, to)
      scope = scope.where("COALESCE(events.end_date, events.start_date) >= ?", from) if from
      scope = scope.where(start_date: ..to) if to
      scope
    end

    def self.overlap_in?(overlap, from, to)
      (from.nil? || overlap.end_date >= from) && (to.nil? || overlap.start_date <= to)
    end

    # The characters of an event: in its universe, all of them, or none found.
    def self.event_characters(universe, ids)
      return {} if ids.nil?

      found = universe.characters.where(id: ids)
      raise Refused, "Character not found" if found.count != ids.uniq.size

      { characters: found.to_a }
    end

    tool("get_timeline", :read, "Get a character's birth and death, age on the Current Day, and events with " \
                                "the character's age during each",
         { character_id: id }) do |input, access|
      character = access.dated_character(input[:character_id])
      Present.timeline(character, character.events.chronological)
    end

    tool("compare_characters", :read, "Compare characters of one universe: each one's events with ages; the events " \
                                      "they share; and overlaps, which are pairs of events with different " \
                                      "characters that share at least a day, one-day events included. With " \
                                      "everyone's ages. Optionally only events within a period",
         { character_ids: ids, from: date, to: date }, required: [:character_ids]) do |input, access|
      characters = access.dated_characters(input[:character_ids])
      universe = characters.first.universe
      comparison = TimelineComparison.new(universe:, characters:)
      shared, overlaps = [comparison.shared, comparison.overlaps].map do |list|
        list.select { |overlap| overlap_in?(overlap, input[:from], input[:to]) }
            .map { |overlap| Present.overlap(overlap) }
      end
      { universe_id: universe.id, current_day: universe.current_day,
        characters: characters.map do |character|
          events = within(character.events.chronological, input[:from], input[:to])
          character.slice(:id, :name, :birth_date, :death_date).symbolize_keys
                   .merge(events: events.map { |event| Present.event_for(event, character) })
        end,
        shared:, overlaps: }
    end

    tool("list_events", :read, "List a universe's events in date order, optionally with a character, with part " \
                               "of a name, or starting after or before a date. Paged, 50 at a time",
         { universe_id: id, character_id: id, name: text, start_after: date, start_before: date, **paging },
         required: [:universe_id]) do |input, access|
      universe = access.timeline_universe(input[:universe_id])
      scope = universe.events.chronological.includes(:characters)
      if input[:character_id]
        character = universe.characters.find_by(id: input[:character_id]) || raise(Refused, "Character not found")
        scope = scope.with_character(character)
      end
      scope = scope.where("events.name ILIKE ?", "%#{Event.sanitize_sql_like(input[:name])}%") if input[:name]
      scope = scope.where("events.start_date > ?", input[:start_after]) if input[:start_after]
      scope = scope.where(events: { start_date: ...input[:start_before] }) if input[:start_before]
      Page.of(scope, input) { |list| list.map { |event| Present.event(event) } }
    end

    tool("get_summary", :read, "Get the text summary of characters' events, in Chronicler's format",
         { character_ids: ids }) do |input, access|
      characters = access.dated_characters(input[:character_ids])
      CharacterSummary.new(characters.first.universe, characters.map(&:id)).to_text
    end

    tool("set_character_dates", :write, "Set a character's birth date, and death date or null",
         { id: id, birth_date: optional_date, death_date: optional_date },
         required: [:id, :birth_date]) do |input, access|
      character = access.dated_character(input[:id])
      character.update!(birth_date: input[:birth_date], death_date: input[:death_date])
      Present.character(character)
    end

    tool("create_event", :write, "Create an event in a universe. Each character must be alive for some of it",
         { universe_id: id, name: text, start_date: date, end_date: optional_date, character_ids: ids },
         required: [:universe_id, :name, :start_date]) do |input, access|
      universe = access.timeline_universe(input[:universe_id])
      event = universe.events.create!(
        name: input[:name], start_date: input[:start_date], end_date: input[:end_date],
        **event_characters(universe, input[:character_ids])
      )
      Present.event(event)
    end

    tool("update_event", :write, "Change an event's name, dates or characters. The characters given replace " \
                                 "its characters; an end_date of null makes it one day",
         { id: id, name: text, start_date: date, end_date: optional_date, character_ids: ids },
         required: [:id]) do |input, access|
      event = access.event(input[:id])
      characters = event_characters(event.universe, input[:character_ids])
      event.update!(input.slice(:name, :start_date, :end_date).merge(characters))
      Present.event(event.reload)
    end

    tool("delete_event", :delete, "Delete an event. Its characters remain", { id: id }) do |input, access|
      access.event(input[:id]).destroy!
      { deleted: true, id: input[:id] }
    end
  end
end
