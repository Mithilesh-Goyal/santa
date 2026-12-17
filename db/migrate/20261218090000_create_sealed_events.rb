class CreateSealedEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :sealed_events do |t|
      t.references :user, null: false, foreign_key: true
      t.string :name, null: false
      t.datetime :drawn_at, null: false

      t.timestamps
    end

    create_table :sealed_participants do |t|
      t.references :sealed_event, null: false, foreign_key: true
      t.string :name, null: false
      t.string :email, null: false
      # SHA-256 of the emailed link token. The raw token is never stored.
      t.string :token_digest, null: false
      # Encrypted id of the person this participant gives a gift to. Nothing in the app reads it
      # except that participant's own reveal page.
      t.text :sealed_receiver
      # Keyed hash of the receiver id: lets the database enforce "each person is received once"
      # without storing who it is.
      t.string :receiver_mac
      t.datetime :invitation_sent_at
      t.datetime :opened_at
      t.datetime :viewed_at

      t.timestamps
    end

    add_index :sealed_participants, :token_digest, unique: true
    add_index :sealed_participants, "sealed_event_id, lower(name)", unique: true, name: "index_sealed_participants_on_event_and_lower_name"
    add_index :sealed_participants, "sealed_event_id, lower(email)", unique: true, name: "index_sealed_participants_on_event_and_lower_email"
    add_index :sealed_participants, [ :sealed_event_id, :receiver_mac ], unique: true, name: "index_sealed_participants_on_event_and_receiver_mac"
  end
end
