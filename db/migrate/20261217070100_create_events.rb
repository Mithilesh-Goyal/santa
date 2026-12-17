class CreateEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :events do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.integer :status, null: false, default: 0
      t.datetime :assignments_generated_at
      t.datetime :expires_at

      t.timestamps
    end

    add_check_constraint :events, "status IN (0, 1)", name: "events_status_valid"
  end
end
