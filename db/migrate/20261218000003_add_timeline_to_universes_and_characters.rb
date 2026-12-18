# frozen_string_literal: true

# A universe can keep a timeline: a Current Day, and birth and death dates on its characters. Dates are
# YYYY-MM-DD strings in the proleptic Gregorian calendar, which Ruby's Date does not use before 1582.
class AddTimelineToUniversesAndCharacters < ActiveRecord::Migration[8.1]
  def change
    change_table :universes, bulk: true do |t|
      t.boolean :timeline, null: false, default: false
      t.string :current_day, limit: 10
    end

    change_table :characters, bulk: true do |t|
      t.string :birth_date, limit: 10
      t.string :death_date, limit: 10
    end
  end
end
