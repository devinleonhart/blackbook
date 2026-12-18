# frozen_string_literal: true

# == Schema Information
#
# Table name: universes
#
#  id          :bigint           not null, primary key
#  current_day :string(10)
#  name        :citext           not null
#  timeline    :boolean          default(FALSE), not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  owner_id    :bigint           not null
#
# Indexes
#
#  index_universes_on_name_and_owner_id  (name,owner_id) UNIQUE
#  index_universes_on_owner_id           (owner_id)
#
# Foreign Keys
#
#  fk_rails_...  (owner_id => users.id)
#
class Universe < ApplicationRecord
  validates :name, presence: true
  validates :name, uniqueness: { scope: :owner_id }
  normalizes :current_day, with: ->(date) { date.strip.presence }

  validates :current_day, presence: true, if: :timeline?
  validates :current_day, calendar_date: true

  belongs_to :owner, class_name: "User", inverse_of: :owned_universes

  has_many :collaborations, inverse_of: :universe, dependent: :destroy
  has_many :collaborators,
           through: :collaborations, class_name: "User",
           source: :user, inverse_of: :contributor_universes

  has_many :characters, inverse_of: :universe, dependent: :destroy
  has_many :images, inverse_of: :universe, dependent: :destroy
  has_many :events, inverse_of: :universe, dependent: :destroy

  scope :accessible_to, lambda { |user|
    left_joins(:collaborations)
      .where("universes.owner_id = :user_id OR collaborations.user_id = :user_id", user_id: user&.id)
      .distinct
  }

  def visible_to_user?(user)
    return false if user.nil?

    owner_id == user.id || collaborations.exists?(user_id: user.id)
  end
end
