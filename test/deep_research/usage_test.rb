# frozen_string_literal: true

require "test_helper"

class UsageTest < DeepResearchTestCase
  def test_holds_usage_fields
    usage = DeepResearch::Usage.new(tokens_in: 100, tokens_out: 50, search_units: 2, cost: 0.02, seconds: 1.5)

    assert_equal 100, usage.tokens_in
    assert_equal 50, usage.tokens_out
    assert_equal 2, usage.search_units
    assert_equal 0.02, usage.cost
    assert_equal 1.5, usage.seconds
  end

  def test_to_h_and_from_h_round_trip
    usage = DeepResearch::Usage.new(tokens_in: 100, tokens_out: 50, search_units: 2, cost: 0.02, seconds: 1.5)
    hash = usage.to_h

    assert_equal usage, DeepResearch::Usage.from_h(hash)
    assert_equal usage, DeepResearch::Usage.from_h(hash.transform_keys(&:to_s))
  end

  def test_allows_unknown_cost
    usage = DeepResearch::Usage.new(tokens_in: 1, tokens_out: 1, search_units: 0, cost: nil, seconds: 0.1)

    assert_nil usage.cost
  end
end
