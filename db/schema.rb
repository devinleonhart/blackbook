# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_18_000004) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "citext"
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", precision: nil, null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "appearances", force: :cascade do |t|
    t.bigint "character_id", null: false
    t.datetime "created_at", null: false
    t.bigint "image_id", null: false
    t.datetime "updated_at", null: false
    t.index ["character_id", "image_id"], name: "index_appearances_on_character_id_and_image_id", unique: true
    t.index ["character_id"], name: "index_appearances_on_character_id"
    t.index ["image_id"], name: "index_appearances_on_image_id"
  end

  create_table "characters", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.citext "name", null: false
    t.bigint "universe_id", null: false
    t.datetime "updated_at", null: false
    t.string "birth_date", limit: 10
    t.string "death_date", limit: 10
    t.index ["name", "universe_id"], name: "index_characters_on_name_and_universe_id", unique: true
    t.index ["universe_id"], name: "index_characters_on_universe_id"
  end

  create_table "collaborations", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "universe_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["universe_id"], name: "index_collaborations_on_universe_id"
    t.index ["user_id", "universe_id"], name: "index_collaborations_on_user_id_and_universe_id", unique: true
    t.index ["user_id"], name: "index_collaborations_on_user_id"
  end

  create_table "event_characters", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.bigint "character_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["character_id"], name: "index_event_characters_on_character_id"
    t.index ["event_id", "character_id"], name: "index_event_characters_on_event_id_and_character_id", unique: true
  end

  create_table "events", force: :cascade do |t|
    t.bigint "universe_id", null: false
    t.string "name", null: false
    t.string "start_date", limit: 10, null: false
    t.string "end_date", limit: 10
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["universe_id", "start_date"], name: "index_events_on_universe_id_and_start_date"
  end

  create_table "image_favorites", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "image_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["image_id"], name: "index_image_favorites_on_image_id"
    t.index ["user_id", "image_id"], name: "index_image_favorites_on_user_id_and_image_id", unique: true
    t.index ["user_id"], name: "index_image_favorites_on_user_id"
  end

  create_table "images", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "universe_id", null: false
    t.datetime "updated_at", null: false
    t.index ["universe_id", "created_at"], name: "index_images_on_universe_id_and_created_at"
  end

  create_table "mcp_tokens", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "machine", null: false
    t.string "digest", null: false
    t.string "scopes", default: [], null: false, array: true
    t.datetime "expires_at", null: false
    t.datetime "revoked_at"
    t.datetime "last_used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["digest"], name: "index_mcp_tokens_on_digest", unique: true
    t.index ["user_id"], name: "index_mcp_tokens_on_user_id"
  end

  create_table "traits", force: :cascade do |t|
    t.bigint "character_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["character_id", "name"], name: "index_traits_on_character_id_and_name", unique: true
    t.index ["character_id"], name: "index_traits_on_character_id"
    t.index ["name"], name: "index_traits_on_name"
  end

  create_table "universes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.citext "name", null: false
    t.bigint "owner_id", null: false
    t.datetime "updated_at", null: false
    t.boolean "timeline", default: false, null: false
    t.string "current_day", limit: 10
    t.index ["name", "owner_id"], name: "index_universes_on_name_and_owner_id", unique: true
    t.index ["owner_id"], name: "index_universes_on_owner_id"
  end

  create_table "users", force: :cascade do |t|
    t.boolean "admin", default: false, null: false
    t.datetime "created_at", null: false
    t.citext "display_name", null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.datetime "remember_created_at", precision: nil
    t.datetime "reset_password_sent_at", precision: nil
    t.string "reset_password_token"
    t.datetime "updated_at", null: false
    t.index ["display_name"], name: "index_users_on_display_name", unique: true
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "appearances", "characters", on_delete: :cascade
  add_foreign_key "appearances", "images", on_delete: :cascade
  add_foreign_key "characters", "universes"
  add_foreign_key "collaborations", "universes", on_delete: :cascade
  add_foreign_key "collaborations", "users", on_delete: :cascade
  add_foreign_key "event_characters", "characters", on_delete: :cascade
  add_foreign_key "event_characters", "events", on_delete: :cascade
  add_foreign_key "events", "universes"
  add_foreign_key "image_favorites", "images"
  add_foreign_key "image_favorites", "users"
  add_foreign_key "images", "universes"
  add_foreign_key "mcp_tokens", "users"
  add_foreign_key "traits", "characters"
  add_foreign_key "universes", "users", column: "owner_id"
end
