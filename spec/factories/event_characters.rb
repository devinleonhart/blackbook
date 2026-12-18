# frozen_string_literal: true

# == Schema Information
#
# Table name: event_characters
#
#  id           :bigint           not null, primary key
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  character_id :bigint           not null
#  event_id     :bigint           not null
#
# Indexes
#
#  index_event_characters_on_character_id               (character_id)
#  index_event_characters_on_event_id_and_character_id  (event_id,character_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (character_id => characters.id) ON DELETE => cascade
#  fk_rails_...  (event_id => events.id) ON DELETE => cascade
#
FactoryBot.define do
  factory :event_character do
    event
    character { association :character, universe: event.universe, birth_date: "2270-01-01" }
  end
end
