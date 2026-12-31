# frozen_string_literal: true

require "test_helper"

class BudgetTest < DeepResearchTestCase
  def test_default_caps_match_the_plan
    budget = DeepResearch::Budget.new

    assert_equal 3, budget.max_rounds
    assert_equal 4, budget.max_researchers
    assert_equal 12, budget.max_tool_calls_per_researcher
    assert_equal 30, budget.max_sources
    assert_nil budget.max_tokens
    assert_nil budget.max_cost
    assert_equal 600, budget.max_seconds
  end

  def test_overrides_caps_and_rejects_unknown_keys
    budget = DeepResearch::Budget.new(max_rounds: 1, max_cost: 0.25)

    assert_equal 1, budget.max_rounds
    assert_equal 0.25, budget.max_cost
    assert_raises(ArgumentError) { DeepResearch::Budget.new(max_bananas: 3) }
  end

  def test_exhausted_checks_each_cap_at_its_boundary
    cases = [
      [{ max_rounds: 2 }, { rounds: 2 }],
      [{ max_researchers: 4 }, { researchers: 4 }],
      [{ max_tool_calls_per_researcher: 12 }, { tool_calls: 12 }],
      [{ max_sources: 3 }, { sources: 3 }],
      [{ max_tokens: 100 }, { tokens: 100 }],
      [{ max_cost: 2.0 }, { cost: 2.0 }],
      [{ max_seconds: 600 }, { seconds: 600 }]
    ]

    cases.each do |caps, usage|
      assert DeepResearch::Budget.new(**caps).exhausted?(usage),
             "expected #{caps} to be exhausted by #{usage}"
    end
  end

  def test_remaining_below_caps_and_ignores_nil_caps
    budget = DeepResearch::Budget.new(max_rounds: 2, max_sources: 3)

    assert budget.remaining?(rounds: 1, sources: 2)
    refute budget.exhausted?(rounds: 1, sources: 2)

    unlimited = DeepResearch::Budget.new(max_cost: nil, max_tokens: nil)
    assert unlimited.remaining?(cost: 1_000_000, tokens: 1_000_000)
  end

  def test_accepts_string_usage_keys
    assert DeepResearch::Budget.new(max_sources: 2).exhausted?("sources" => 2)
  end

  def test_configuration_budgets_are_independent
    first = DeepResearch::Configuration.new
    second = DeepResearch::Configuration.new
    first.budget.max_rounds = 1

    assert_equal 1, first.budget.max_rounds
    assert_equal 3, second.budget.max_rounds
  end
end
