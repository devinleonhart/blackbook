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

  belongs_to :universe, inverse_of: :characters

  has_many :appearances, inverse_of: :character, dependent: :destroy
  has_many :traits, inverse_of: :character, dependent: :destroy
  has_many :event_characters, inverse_of: :character, dependent: :delete_all
  has_many :events, through: :event_characters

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
end
