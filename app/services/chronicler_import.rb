# frozen_string_literal: true

# Loads a Chronicler export into a universe: dates onto its characters, events with their characters, the
# Current Day, and group memberships as traits. Characters are matched by name, ignoring case and the kind of
# quote mark; a mapping names the rest, with nil meaning a new character. All or nothing, and only once.
class ChroniclerImport
  class Refused < StandardError; end

  Result = Data.define(:matched, :created, :unmatched, :events, :links, :traits, :current_day)

  QUOTES = { "“" => '"', "”" => '"', "‘" => "'", "’" => "'" }.freeze

  def initialize(universe:, export:, mapping: {}, dry_run: false)
    @universe = universe
    @people = export.fetch("characters")
    @events = export.fetch("events")
    @mapping = mapping
    @dry_run = dry_run
  end

  def call
    raise Refused, "#{@universe.name} already has events" if @universe.events.exists?

    targets = match
    unmatched = @people.map { |person| person["name"] }.reject { |name| targets.key?(name) }
    raise Refused, "No match or mapping for: #{unmatched.join(', ')}" if unmatched.any? && !@dry_run

    return result(targets, unmatched, traits: 0) if @dry_run

    traits = 0
    ActiveRecord::Base.transaction do
      @universe.update!(timeline: true, current_day:)
      characters = save_characters(targets)
      traits = add_traits(characters)
      create_events(characters)
    end
    result(targets, [], traits:)
  end

  private

  # Chronicler name => Blackbook name, or nil for a character to create. Names without either are left out.
  def match
    by_name = @universe.characters.pluck(:name).index_by { |name| fold(name) }
    targets = @people.each_with_object({}) do |person, found|
      name = person["name"]
      if by_name.key?(fold(name))
        found[name] = by_name[fold(name)]
      elsif @mapping.key?(name)
        found[name] = mapped(name, by_name)
      end
    end
    refuse_shared(targets)
    targets
  end

  def mapped(name, by_name)
    target = @mapping[name]
    return nil if target.nil?

    by_name.fetch(fold(target)) do
      raise Refused, "#{name} is mapped to #{target}, who is not in #{@universe.name}"
    end
  end

  def refuse_shared(targets)
    targets.compact.group_by(&:last).each do |target, pairs|
      next if pairs.one?

      raise Refused, "#{pairs.map(&:first).to_sentence} both map to #{target}"
    end
  end

  def fold(name)
    name.gsub(Regexp.union(QUOTES.keys), QUOTES).downcase
  end

  def current_day
    @events.find { |event| event["is_current_day"] }&.fetch("start_date")
  end

  # Chronicler id => Blackbook character.
  def save_characters(targets)
    existing = @universe.characters.index_by(&:name)
    @people.to_h do |person|
      target = targets[person["name"]]
      character = target ? existing.fetch(target) : @universe.characters.build(name: person["name"])
      character.update!(birth_date: person["birth_date"], death_date: person["death_date"])
      [person["id"], character]
    end
  end

  def add_traits(characters)
    @people.sum do |person|
      character = characters.fetch(person["id"])
      person["groups"].count do |group|
        character.traits.find_or_create_by!(name: group.strip.downcase).previously_new_record?
      end
    end
  end

  def create_events(characters)
    imported_events.each do |event|
      @universe.events.create!(
        name: event["name"], start_date: event["start_date"], end_date: event["end_date"],
        characters: event["character_ids"].map { |id| characters.fetch(id) }
      )
    rescue ActiveRecord::RecordInvalid => error
      raise Refused, "Event #{event['name']} (#{event['start_date']}): #{error.record.errors.full_messages.to_sentence}"
    end
  end

  def imported_events
    @events.reject { |event| event["is_current_day"] }
  end

  def result(targets, unmatched, traits:)
    Result.new(
      matched: targets.count { |_, target| target }, created: targets.select { |_, target| target.nil? }.keys,
      unmatched:, events: imported_events.size, links: imported_events.sum { |event| event["character_ids"].size },
      traits:, current_day:
    )
  end
end
