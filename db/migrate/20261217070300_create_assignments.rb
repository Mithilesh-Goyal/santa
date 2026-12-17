class CreateAssignments < ActiveRecord::Migration[8.1]
  def change
    create_table :assignments do |t|
      t.references :event, null: false, foreign_key: true
      t.bigint :giver_id, null: false
      t.bigint :receiver_id, null: false

      t.timestamps
    end

    add_index :assignments, [ :event_id, :giver_id ], unique: true
    add_index :assignments, [ :event_id, :receiver_id ], unique: true
    add_index :assignments, :giver_id
    add_index :assignments, :receiver_id

    add_check_constraint :assignments, "giver_id <> receiver_id", name: "assignments_no_self_assignment"

    # Giver and receiver must belong to the same event as the assignment.
    add_foreign_key :assignments, :participants, column: [ :giver_id, :event_id ], primary_key: [ :id, :event_id ], name: "fk_assignments_giver_in_event"
    add_foreign_key :assignments, :participants, column: [ :receiver_id, :event_id ], primary_key: [ :id, :event_id ], name: "fk_assignments_receiver_in_event"
  end
end
