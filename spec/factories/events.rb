# frozen_string_literal: true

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
FactoryBot.define do
  factory :event do
    association :universe, :timeline
    sequence(:name) { |n| "Event #{n}" }
    start_date { "2294-06-10" }
  end
end
