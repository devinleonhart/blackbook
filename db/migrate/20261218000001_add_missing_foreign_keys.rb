# frozen_string_literal: true

# Images, appearances and collaborations had no foreign keys, so rows outlived the records they point to.
# Broken appearances and collaborations go first, since a key cannot be added over them. An image without a
# universe is not deleted here, which would leave its file behind: the migration fails instead.
#
# Appearances and collaborations go with their image, character, user or universe: they have no callbacks to
# skip. An image is only ever deleted through its model, which removes its file, so its universe refuses
# deletion while images remain.
class AddMissingForeignKeys < ActiveRecord::Migration[8.1]
  def up
    execute "DELETE FROM appearances WHERE image_id NOT IN (SELECT id FROM images)"
    execute "DELETE FROM appearances WHERE character_id NOT IN (SELECT id FROM characters)"
    execute "DELETE FROM collaborations WHERE user_id NOT IN (SELECT id FROM users)"
    execute "DELETE FROM collaborations WHERE universe_id NOT IN (SELECT id FROM universes)"

    add_foreign_key :appearances, :images, on_delete: :cascade
    add_foreign_key :appearances, :characters, on_delete: :cascade
    add_foreign_key :collaborations, :users, on_delete: :cascade
    add_foreign_key :collaborations, :universes, on_delete: :cascade
    add_foreign_key :images, :universes
  end

  def down
    remove_foreign_key :images, :universes
    remove_foreign_key :collaborations, :universes
    remove_foreign_key :collaborations, :users
    remove_foreign_key :appearances, :characters
    remove_foreign_key :appearances, :images
  end
end
