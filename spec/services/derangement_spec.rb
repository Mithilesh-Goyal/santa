require "rails_helper"

RSpec.describe Draw::Derangement do
  def check(items, pairs)
    expect(pairs.map(&:first)).to match_array(items)
    expect(pairs.map(&:last)).to match_array(items)
    expect(pairs.none? { |giver, receiver| giver == receiver }).to be(true)
  end

  it "never maps anyone to themselves and uses everyone exactly once, many times over" do
    items = (1..8).to_a
    500.times { check(items, described_class.pairs(items)) }
  end

  it "handles two participants (the only derangement is a swap)" do
    pairs = described_class.pairs([ 1, 2 ])
    expect(pairs).to contain_exactly([ 1, 2 ], [ 2, 1 ])
  end

  it "handles a large list" do
    items = (1..1000).to_a
    check(items, described_class.pairs(items))
  end

  it "refuses fewer than two items" do
    expect { described_class.pairs([ 1 ]) }.to raise_error(ArgumentError)
    expect { described_class.pairs([]) }.to raise_error(ArgumentError)
  end

  it "is random: all 2 derangements of 3 items show up" do
    seen = Set.new
    200.times { seen << described_class.pairs([ 1, 2, 3 ]).map(&:last) }
    expect(seen).to eq(Set[[ 2, 3, 1 ], [ 3, 1, 2 ]])
  end

  it "is uniform over derangements of 4 items (9 of them)" do
    counts = Hash.new(0)
    9_000.times { counts[described_class.pairs([ 1, 2, 3, 4 ]).map(&:last)] += 1 }
    expect(counts.size).to eq(9)
    expect(counts.values).to all(be_between(800, 1200)) # expected ~1000 each
  end

  it "raises instead of returning an invalid arrangement when it can't find one" do
    stub_const("Draw::Derangement::MAX_ATTEMPTS", 3)
    stub = [ 1, 2, 3 ]
    allow(stub).to receive(:shuffle).and_return(stub)
    expect { described_class.pairs(stub) }.to raise_error(Draw::GenerationFailed)
  end
end
