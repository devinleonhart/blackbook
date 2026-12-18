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
FactoryBot.define do
  factory :universe do
    sequence(:name) { |n| "Test Universe #{n}" }
    association :owner, factory: :user

    trait :timeline do
      timeline { true }
      current_day { "2300-09-25" }
    end
  end
end
