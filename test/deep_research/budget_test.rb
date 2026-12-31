# frozen_string_literal: true

require "test_helper"

class BudgetTest < DeepResearchTestCase
  def test_defaults_match_the_plan
    budget = DeepResearch::Budget.new

    assert_equal 3, budget.max_rounds
    assert_equal 4, budget.max_researchers
    assert_equal 12, budget.max_tool_calls_per_researcher
    assert_equal 30, budget.max_sources
    assert_nil budget.max_tokens
    assert_nil budget.max_cost
    assert_equal 600, budget.max_seconds
  end

  def test_overrides_caps
    budget = DeepResearch::Budget.new(max_rounds: 1, max_sources: 5, max_cost: 0.25)

    assert_equal 1, budget.max_rounds
    assert_equal 5, budget.max_sources
    assert_equal 0.25, budget.max_cost
    assert_equal 4, budget.max_researchers
  end

  def test_rejects_unknown_caps
    error = assert_raises(ArgumentError) do
      DeepResearch::Budget.new(max_bananas: 3)
    end

    assert_match "max_bananas", error.message
  end

  def test_not_exhausted_with_no_usage
    budget = DeepResearch::Budget.new

    assert budget.remaining?
    refute budget.exhausted?
  end

  def test_exhausted_when_a_cap_is_reached
    budget = DeepResearch::Budget.new(max_rounds: 2, max_sources: 3)

    refute budget.exhausted?(rounds: 1, sources: 2)
    assert budget.exhausted?(rounds: 2, sources: 0)
    assert budget.exhausted?(rounds: 0, sources: 3)
    assert budget.exhausted?(rounds: 0, sources: 4)
  end

  def test_nil_caps_are_ignored
    budget = DeepResearch::Budget.new(max_cost: nil, max_tokens: nil)

    assert budget.remaining?(cost: 1_000_000, tokens: 1_000_000)
  end

  def test_checks_every_usage_key
    assert DeepResearch::Budget.new(max_tokens: 100).exhausted?(tokens: 100)
    assert DeepResearch::Budget.new(max_cost: 2.0).exhausted?(cost: 2.0)
    assert DeepResearch::Budget.new(max_seconds: 600).exhausted?(seconds: 601)
    assert DeepResearch::Budget.new(max_tool_calls_per_researcher: 12).exhausted?(tool_calls: 12)
    assert DeepResearch::Budget.new(max_researchers: 4).exhausted?(researchers: 4)
  end

  def test_accepts_string_usage_keys
    budget = DeepResearch::Budget.new(max_sources: 2)

    assert budget.exhausted?("sources" => 2)
  end

  def test_to_h_returns_all_caps
    caps = DeepResearch::Budget.new(max_rounds: 2).to_h

    assert_equal 2, caps[:max_rounds]
    assert_equal 600, caps[:max_seconds]
    assert_equal DeepResearch::Budget::DEFAULTS.keys.sort, caps.keys.sort
  end

  def test_configuration_has_an_independent_budget
    first = DeepResearch::Configuration.new
    second = DeepResearch::Configuration.new
    first.budget.max_rounds = 1

    assert_instance_of DeepResearch::Budget, first.budget
    assert_equal 1, first.budget.max_rounds
    assert_equal 3, second.budget.max_rounds
  end

  def test_configuration_accepts_budget_hash
    config = DeepResearch::Configuration.new(budget: { max_rounds: 2 })

    assert_equal 2, config.budget.max_rounds
  end
end
