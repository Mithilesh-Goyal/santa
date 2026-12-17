module Draw
  # Produces a uniformly random derangement: a permutation in which no element stays in place.
  #
  # Rejection sampling: draw uniformly random permutations (Fisher-Yates) and keep the first one
  # without a fixed point. Every derangement is equally likely, and about 1 in e (~36.8%) of random
  # permutations qualify, so the expected number of draws is ~2.7 regardless of list size.
  module Derangement
    MAX_ATTEMPTS = 10_000

    # Returns an array of [giver, receiver] pairs for the given items.
    def self.pairs(items, random: SecureRandom)
      items = items.to_a
      raise ArgumentError, "at least two items are required" if items.size < 2

      MAX_ATTEMPTS.times do
        shuffled = items.shuffle(random: random)
        return items.zip(shuffled) if items.each_index.none? { |i| items[i] == shuffled[i] }
      end

      raise GenerationFailed, "could not find a valid arrangement"
    end
  end
end
