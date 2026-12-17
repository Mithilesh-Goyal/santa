class CreateParticipants < ActiveRecord::Migration[8.1]
  def change
    create_table :participants do |t|
      t.references :event, null: false, foreign_key: true
      t.string :name, null: false
      t.string :email
      t.string :invitation_token_digest, null: false
      t.text :invitation_token_secret
      t.datetime :invitation_token_created_at, null: false
      t.datetime :opened_at
      t.datetime :assignment_viewed_at

      t.timestamps
    end

    add_index :participants, :invitation_token_digest, unique: true
    add_index :participants, "event_id, lower(name)", unique: true, name: "index_participants_on_event_and_lower_name"
    # Target of the composite foreign keys on assignments.
    add_index :participants, [ :id, :event_id ], unique: true
  end
end
