# frozen_string_literal: true

# Events on a universe's timeline, and the characters in each. Dates are YYYY-MM-DD strings, as on characters.
class CreateEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :events do |t|
      t.references :universe, null: false, index: false, foreign_key: true
      t.string :name, null: false
      t.string :start_date, limit: 10, null: false
      t.string :end_date, limit: 10
      t.timestamps
    end
    add_index :events, [:universe_id, :start_date]

    create_table :event_characters do |t|
      t.references :event, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :character, null: false, foreign_key: { on_delete: :cascade }
      t.timestamps
    end
    add_index :event_characters, [:event_id, :character_id], unique: true
  end
end
