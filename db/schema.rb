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

ActiveRecord::Schema[8.1].define(version: 2026_12_18_090000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "assignments", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.bigint "giver_id", null: false
    t.bigint "receiver_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id", "giver_id"], name: "index_assignments_on_event_id_and_giver_id", unique: true
    t.index ["event_id", "receiver_id"], name: "index_assignments_on_event_id_and_receiver_id", unique: true
    t.index ["event_id"], name: "index_assignments_on_event_id"
    t.index ["giver_id"], name: "index_assignments_on_giver_id"
    t.index ["receiver_id"], name: "index_assignments_on_receiver_id"
    t.check_constraint "giver_id <> receiver_id", name: "assignments_no_self_assignment"
  end

  create_table "audit_events", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.bigint "user_id"
    t.string "action", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.index ["event_id", "created_at"], name: "index_audit_events_on_event_id_and_created_at"
    t.index ["event_id"], name: "index_audit_events_on_event_id"
    t.index ["user_id"], name: "index_audit_events_on_user_id"
  end

  create_table "events", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "name", null: false
    t.integer "status", default: 0, null: false
    t.datetime "assignments_generated_at"
    t.datetime "expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_events_on_user_id"
    t.check_constraint "status = ANY (ARRAY[0, 1])", name: "events_status_valid"
  end

  create_table "participants", force: :cascade do |t|
    t.bigint "event_id", null: false
    t.string "name", null: false
    t.string "email"
    t.string "invitation_token_digest", null: false
    t.text "invitation_token_secret"
    t.datetime "invitation_token_created_at", null: false
    t.datetime "opened_at"
    t.datetime "assignment_viewed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "event_id, lower((name)::text)", name: "index_participants_on_event_and_lower_name", unique: true
    t.index ["event_id"], name: "index_participants_on_event_id"
    t.index ["id", "event_id"], name: "index_participants_on_id_and_event_id", unique: true
    t.index ["invitation_token_digest"], name: "index_participants_on_invitation_token_digest", unique: true
  end

  create_table "sealed_events", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "name", null: false
    t.datetime "drawn_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sealed_events_on_user_id"
  end

  create_table "sealed_participants", force: :cascade do |t|
    t.bigint "sealed_event_id", null: false
    t.string "name", null: false
    t.string "email", null: false
    t.string "token_digest", null: false
    t.text "sealed_receiver"
    t.string "receiver_mac"
    t.datetime "invitation_sent_at"
    t.datetime "opened_at"
    t.datetime "viewed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "sealed_event_id, lower((email)::text)", name: "index_sealed_participants_on_event_and_lower_email", unique: true
    t.index "sealed_event_id, lower((name)::text)", name: "index_sealed_participants_on_event_and_lower_name", unique: true
    t.index ["sealed_event_id", "receiver_mac"], name: "index_sealed_participants_on_event_and_receiver_mac", unique: true
    t.index ["sealed_event_id"], name: "index_sealed_participants_on_sealed_event_id"
    t.index ["token_digest"], name: "index_sealed_participants_on_token_digest", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "name", null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.integer "role", default: 0, null: false
    t.datetime "remember_created_at"
    t.integer "failed_attempts", default: 0, null: false
    t.string "unlock_token"
    t.datetime "locked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["unlock_token"], name: "index_users_on_unlock_token", unique: true
  end

  add_foreign_key "assignments", "events"
  add_foreign_key "assignments", "participants", column: ["giver_id", "event_id"], primary_key: ["id", "event_id"], name: "fk_assignments_giver_in_event"
  add_foreign_key "assignments", "participants", column: ["receiver_id", "event_id"], primary_key: ["id", "event_id"], name: "fk_assignments_receiver_in_event"
  add_foreign_key "audit_events", "events"
  add_foreign_key "audit_events", "users", on_delete: :nullify
  add_foreign_key "events", "users"
  add_foreign_key "participants", "events"
  add_foreign_key "sealed_events", "users"
  add_foreign_key "sealed_participants", "sealed_events"
end
