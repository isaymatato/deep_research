# frozen_string_literal: true

require "test_helper"

class PersistenceMemoryTest < DeepResearchTestCase
  def test_creates_and_loads_run_header
    memory = DeepResearch::Persistence::Memory.new
    run = memory.create_run(question: "How?", clarifications: { "scope" => "recent" })

    assert_equal run, memory.load_run(run.id)
    assert_equal "How?", run.question
    assert_equal({ "scope" => "recent" }, run.clarifications)
    assert_equal :pending, run.status
    assert_nil memory.load_run("missing")
  end

  def test_persists_run_progress_fields_granularly
    memory = DeepResearch::Persistence::Memory.new
    run = memory.create_run(question: "Q")
    memory.save_brief(run.id, "Brief")
    memory.update_status(run.id, :writing)
    memory.update_cursor(run.id, "section-2")
    usage = DeepResearch::Usage.new(tokens_in: 10, tokens_out: 5, search_units: 2, cost: 0.1, seconds: 3.0)
    saved = memory.save_usage(run.id, usage)

    assert_equal [:writing, "Brief", "section-2", usage], [saved.status, saved.brief, saved.cursor, saved.usage]
    assert_equal saved, memory.load_run(run.id)
    assert_raises(KeyError) { memory.save_brief("missing", "x") }
  end

  def test_saves_plan_and_loads_subtasks_by_id
    memory = DeepResearch::Persistence::Memory.new
    run = memory.create_run(question: "Q")
    saved = memory.save_plan(
      run.id,
      outline: [{ section: "A" }],
      subtasks: [
        { objective: "One", boundaries: "B", expected_output: "O", initial_queries: ["q1"] },
        { objective: "Two" }
      ]
    )

    assert_equal [1, 2], saved.map(&:id)
    assert_equal "One", saved.first.objective
    assert_equal ["q1"], saved.first.initial_queries
    assert_equal [{ section: "A" }], memory.load_run(run.id).outline
    assert_equal saved, memory.subtasks_for(run.id)
    assert_equal "Two", memory.subtask(run.id, 2).objective
    assert_nil memory.subtask(run.id, 99)
    assert_raises(KeyError) { memory.subtasks_for("missing") }
  end
end
