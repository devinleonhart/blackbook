# frozen_string_literal: true

# Something that happened on a universe's timeline, with the characters in it. A character must be alive
# for some of it: born by its last day and not dead before its first.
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
class Event < ApplicationRecord
  belongs_to :universe, inverse_of: :events

  has_many :event_characters, inverse_of: :event, dependent: :delete_all
  has_many :characters, through: :event_characters

  normalizes :name, with: ->(name) { name.strip }
  normalizes :start_date, :end_date, with: ->(date) { date.strip.presence }

  validates :name, :start_date, presence: true
  validates :start_date, :end_date, calendar_date: true
  validate :universe_has_timeline
  validate :end_not_before_start
  validate :characters_belong_and_are_alive, if: -> { new_record? || dates_changed? || @characters_changed }

  after_save { @characters_changed = false }

  scope :chronological, -> { order(:start_date, :id) }
  scope :named, ->(part) { where("events.name ILIKE ?", "%#{sanitize_sql_like(part)}%") }
  scope :with_character, ->(character) { where(id: EventCharacter.where(character:).select(:event_id)) }
  scope :with_trait, lambda { |name|
    where(id: EventCharacter.where(character_id: Trait.where(name:).select(:character_id)).select(:event_id))
  }

  # Assigning to a saved event writes the links at once, inside the transaction `update` opens, so a refused
  # change of characters is rolled back. The flag makes validation check the new set.
  def character_ids=(ids)
    @characters_changed = true
    super
  end

  def characters=(records)
    @characters_changed = true
    super
  end

  def last_day
    end_date || start_date
  end

  private

  def dates_changed?
    will_save_change_to_start_date? || will_save_change_to_end_date?
  end

  def universe_has_timeline
    errors.add(:universe, "needs the timeline") if universe && !universe.timeline?
  end

  def end_not_before_start
    return unless CalendarDate.valid?(start_date) && CalendarDate.valid?(end_date)

    errors.add(:end_date, "can't be before the start date") if end_date < start_date
  end

  def characters_belong_and_are_alive
    return unless CalendarDate.valid?(start_date) && CalendarDate.valid?(last_day)

    characters.sort_by(&:name).each { |character| check_character(character) }
  end

  def check_character(character)
    name = character.name
    return errors.add(:characters, "must be in this universe: #{name} is not") if character.universe_id != universe_id

    case character.lifespan.problem_during(start_date, last_day)
    when :undated
      errors.add(:characters, "must have a birth date: #{name} has none")
    when :unborn
      errors.add(:characters, "must have been born: #{name} was born #{character.birth_date}, " \
                              "and the event ends #{last_day}")
    when :dead
      errors.add(:characters, "must be alive: #{name} died #{character.death_date}, " \
                              "and the event starts #{start_date}")
    end
  end
end
