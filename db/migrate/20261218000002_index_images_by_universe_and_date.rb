# frozen_string_literal: true

# A universe's images are listed newest first. The new index also serves every lookup by universe alone.
class IndexImagesByUniverseAndDate < ActiveRecord::Migration[8.1]
  def change
    add_index :images, [:universe_id, :created_at]
    remove_index :images, :universe_id
  end
end
