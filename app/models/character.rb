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
class Character < ApplicationRecord
  validates :name, presence: true
  validates :name, uniqueness: { scope: :universe_id }
  normalizes :birth_date, :death_date, with: ->(date) { date.strip.presence }

  validates :birth_date, :death_date, calendar_date: true
  validate :dates_need_a_timeline
  validate :death_not_before_birth
  validate :dates_fit_events, on: :update, if: -> { birth_date_changed? || death_date_changed? }

  belongs_to :universe, inverse_of: :characters

  has_many :appearances, inverse_of: :character, dependent: :destroy
  has_many :traits, inverse_of: :character, dependent: :destroy
  has_many :event_characters, inverse_of: :character, dependent: :delete_all
  has_many :events, through: :event_characters

  scope :undated, -> { where(birth_date: nil) }
  scope :dated, -> { where.not(birth_date: nil) }

  def lifespan
    Lifespan.new(birth_date:, death_date:)
  end

  # Their age between two days, or on one, such as "29" or "29–32". Nil without a birth date.
  def age_during(first_day, last_day = nil)
    AgeCalculator.range(birth_date, first_day, last_day, death_date) if birth_date
  end

  private

  # Checked only when a date changes, so turning a universe's timeline off leaves its characters editable.
  def dates_need_a_timeline
    return if universe.nil? || universe.timeline?

    [:birth_date, :death_date].each do |attribute|
      next if self[attribute].blank? || !will_save_change_to_attribute?(attribute)

      errors.add(attribute, "needs a universe with the timeline")
    end
  end

  # YYYY-MM-DD strings sort in date order.
  def death_not_before_birth
    return unless CalendarDate.valid?(birth_date) && CalendarDate.valid?(death_date)
    return unless death_date < birth_date

    errors.add(:death_date, "can't be before the birth date")
  end

  # The events already recorded must still be possible.
  def dates_fit_events
    return if errors.include?(:birth_date) || errors.include?(:death_date)

    conflicts = events.chronological.group_by { |event| lifespan.problem_during(event.start_date, event.last_day) }
    refuse_date(:birth_date, "is needed by events", conflicts[:undated], &:name)
    refuse_date(:birth_date, "is after events end", conflicts[:unborn]) { |e| "#{e.name} (#{e.last_day})" }
    refuse_date(:death_date, "is before events start", conflicts[:dead]) { |e| "#{e.name} (#{e.start_date})" }
  end

  def refuse_date(attribute, message, conflicts, &)
    return if conflicts.nil?

    named = conflicts.first(3).map(&).join(", ")
    rest = conflicts.size - 3
    errors.add(attribute, "#{message}: #{named}#{" and #{rest} more" if rest.positive?}")
  end
end
