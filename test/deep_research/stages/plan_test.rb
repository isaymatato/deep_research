# frozen_string_literal: true

require "json"
require "test_helper"

class PlanStageTest < DeepResearchTestCase
  def setup
    super
    @config = DeepResearch::Configuration.new(lead_model: "gpt-6.1-sol")
    @stage = DeepResearch::Stages::Plan.new(config: @config)
  end

  def test_maps_a_valid_plan_to_records
    stub_replies(
      JSON.generate(
        outline: [{ section: "Scheduler", points: ["Design", "Limits"] }],
        subtasks: [
          {
            objective: "Scheduler design",
            boundaries: "Do not cover migration",
            expected_output: "Design summary",
            initial_queries: ["Ruby 4 Ractor scheduler", "Ractor source"]
          },
          {
            objective: "Migration",
            boundaries: "Do not cover internals",
            expected_output: "Migration guide",
            initial_queries: ["Ractor migration"]
          }
        ]
      )
    )

    result = @stage.call("How does the Ractor scheduler work?")

    assert_equal ["Scheduler", ["Design", "Limits"]],
                 [result.outline.first.section, result.outline.first.points]
    assert_equal 2, result.subtasks.size
    first = result.subtasks.first
    assert_equal(
      ["Scheduler design", "Do not cover migration", "Design summary",
       ["Ruby 4 Ractor scheduler", "Ractor source"]],
      [first.objective, first.boundaries, first.expected_output, first.initial_queries]
    )
    assert_equal ["Ractor migration"], result.subtasks.last.initial_queries
    assert_no_llm_requests only: :judge
  end

  def test_enforces_subtask_cap_with_a_retry
    @config.budget.max_researchers = 2
    stub_replies(
      plan_json(%w[A B C]),
      plan_json(%w[A B])
    )

    result = @stage.call("Brief")

    assert_equal %w[A B], result.subtasks.map(&:objective)
    assert_llm_requests 2, only: :chat
  end

  def test_raises_after_subtask_cap_retries_exhausted
    @config.budget.max_researchers = 1
    stub_replies(plan_json(%w[A B]))

    assert_raises(RubyLLM::OutputValidationError) { @stage.call("Brief") }
    assert_llm_requests 2, only: :chat
  end

  private

  def plan_json(objectives)
    JSON.generate(
      outline: [{ section: "Section", points: ["Point"] }],
      subtasks: objectives.map do |objective|
        {
          objective: objective,
          boundaries: "Boundaries",
          expected_output: "Expected",
          initial_queries: ["#{objective} query"]
        }
      end
    )
  end
end
