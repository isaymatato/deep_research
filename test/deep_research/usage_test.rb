# frozen_string_literal: true

require "test_helper"

class UsageTest < DeepResearchTestCase
  def test_from_h_accepts_string_keys
    original = DeepResearch::Usage.new(
      tokens_in: 100,
      tokens_out: 50,
      search_units: 2,
      cost: nil,
      seconds: 1.5
    )

    assert_equal original, DeepResearch::Usage.from_h(original.to_h.transform_keys(&:to_s))
  end
end
