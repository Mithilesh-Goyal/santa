module Draw
  # Adds many participants from pasted text; names are separated by new lines, commas or semicolons.
  # Duplicates and invalid names are skipped and reported, the rest are saved.
  class ParticipantImporter
    Result = Struct.new(:created, :skipped, keyword_init: true)

    MAX_BATCH = 200

    def self.call(event, text)
      names = text.to_s.split(/[\r\n,;]+/).map { |n| n.squish }.reject(&:blank?).first(MAX_BATCH)
      created = []
      skipped = []

      Event.transaction do
        names.each do |name|
          participant = Participant.new(event: event, name: name)
          if participant.save
            created << participant
          else
            skipped << "#{name} (#{participant.errors.full_messages.to_sentence})"
          end
        end
      end

      Result.new(created: created, skipped: skipped)
    end
  end
end
