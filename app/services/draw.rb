# Namespace for the Secret Santa drawing services.
module Draw
  class Error < StandardError; end
  class NotEnoughParticipants < Error; end
  class AlreadyGenerated < Error; end
  class NotGenerated < Error; end
  class GenerationFailed < Error; end
end
