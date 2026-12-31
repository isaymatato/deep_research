# frozen_string_literal: true

require "test_helper"

class PersistenceMemoryTest < DeepResearchTestCase
  def setup
    super
    @memory = DeepResearch::Persistence::Memory.new
  end

  def test_creates_and_loads_run_header
    run = @memory.create_run(question: "How?", clarifications: { "scope" => "recent" })

    assert_equal run, @memory.load_run(run.id)
    assert_equal "How?", run.question
    assert_equal({ "scope" => "recent" }, run.clarifications)
    assert_equal :pending, run.status
    assert_nil @memory.load_run("missing")
  end

  def test_updates_run_progress_fields
    run = @memory.create_run(question: "Q")
    @memory.save_brief(run.id, "Brief")
    @memory.update_status(run.id, :writing)
    @memory.update_cursor(run.id, "section-2")
    usage = DeepResearch::Usage.new(tokens_in: 10, tokens_out: 5, search_units: 2, cost: 0.1, seconds: 3.0)
    saved = @memory.save_usage(run.id, usage)

    assert_equal [:writing, "Brief", "section-2", usage], [saved.status, saved.brief, saved.cursor, saved.usage]
    assert_equal saved, @memory.load_run(run.id)
    assert_raises(KeyError) { @memory.save_brief("missing", "x") }
  end

  def test_saves_plan_and_loads_subtasks_by_id
    run = @memory.create_run(question: "Q")
    saved = @memory.save_plan(
      run.id,
      outline: [{ section: "A" }],
      subtasks: [
        { objective: "One", boundaries: "B", expected_output: "O", initial_queries: ["q1"] },
        { objective: "Two" }
      ]
    )

    assert_equal 2, saved.size
    refute_equal saved.first.id, saved.last.id
    assert_equal "One", saved.first.objective
    assert_equal ["B", "O", ["q1"]], [saved.first.boundaries, saved.first.expected_output, saved.first.initial_queries]
    assert_equal [{ section: "A" }], @memory.load_run(run.id).outline
    assert_equal saved, @memory.subtasks_for(run.id)
    assert_equal "Two", @memory.subtask(run.id, saved.last.id).objective
    missing = Object.new
    assert_nil @memory.subtask(run.id, missing)
    assert_raises(KeyError) { @memory.subtasks_for("missing") }
  end

  def test_adds_normalized_sources_and_dedupes
    run = @memory.create_run(question: "Q")
    first = @memory.add_source(run.id, url: "HTTP://Example.COM:80/a#frag", title: "Example")
    duplicate = @memory.add_source(run.id, url: "http://example.com/a", title: "Other")
    second = @memory.add_source(run.id, url: "https://example.com/b")

    assert_equal first, duplicate
    assert_equal "http://example.com/a", first.url
    refute_equal first.id, second.id
    assert_equal [first, second], @memory.source_metadata(run.id)
    assert_equal first, @memory.source(run.id, first.id)
    assert_nil @memory.source(run.id, Object.new)
    assert_raises(KeyError) { @memory.add_source("missing", url: "https://example.com") }
  end

  def test_accepts_custom_id_generator
    ids = ["run-id", "subtask-id", "source-id"].each
    memory = DeepResearch::Persistence::Memory.new(id_generator: -> { ids.next })
    run = memory.create_run(question: "Q")
    subtask = memory.save_plan(run.id, outline: [], subtasks: [{ objective: "One" }]).first
    source = memory.add_source(run.id, url: "https://example.com")

    assert_equal ["run-id", "subtask-id", "source-id"], [run.id, subtask.id, source.id]
  end

  def test_writes_snapshots_once_and_reads_them_separately
    run = @memory.create_run(question: "Q")
    source = @memory.add_source(run.id, url: "https://example.com", title: "Example")
    fetched_at = Time.utc(2026, 1, 2)
    text = @memory.write_snapshot(run.id, source.id, "# Body", fetched_at: fetched_at)

    assert_equal "# Body", text
    assert_equal "# Body", @memory.read_snapshot(run.id, source.id)
    assert_equal fetched_at, @memory.source(run.id, source.id).fetched_at
    assert_equal text, @memory.write_snapshot(run.id, source.id, "# Body")
    assert_raises(ArgumentError) { @memory.write_snapshot(run.id, source.id, "different") }
    missing = Object.new
    assert_raises(KeyError) { @memory.write_snapshot(run.id, missing, "text") }
    assert_nil @memory.read_snapshot(run.id, missing)
  end

  def test_writes_findings_once_per_subtask
    run = @memory.create_run(question: "Q")
    subtasks = @memory.save_plan(run.id, outline: [], subtasks: [{ objective: "One" }, { objective: "Two" }])
    source = @memory.add_source(run.id, url: "https://example.com")
    claim = DeepResearch::Persistence::Claim.new(claim: "Ruby 4 released", quote: "Ruby 4.0", source_id: source.id)
    findings = DeepResearch::Persistence::Findings.new(claims: [claim], open_questions: ["What changed?"])
    empty = DeepResearch::Persistence::Findings.new

    saved = @memory.write_findings(run.id, subtasks.first.id, findings)

    assert_equal findings, saved
    assert_equal findings, @memory.read_findings(run.id, subtasks.first.id)
    assert_nil @memory.read_findings(run.id, subtasks.last.id)
    assert_equal saved, @memory.write_findings(run.id, subtasks.first.id, findings)
    assert_raises(ArgumentError) { @memory.write_findings(run.id, subtasks.first.id, empty) }
    assert_raises(KeyError) { @memory.write_findings(run.id, Object.new, empty) }
  end

  def test_claims_are_exclusive_renewable_and_releasable
    run = @memory.create_run(question: "Q")
    now = Time.utc(2026, 1, 2)

    assert @memory.claim_run(run.id, token: "a", ttl: 10, now: now)
    refute @memory.claim_run(run.id, token: "b", ttl: 10, now: now + 5)
    refute @memory.release_claim(run.id, token: "b")
    assert @memory.claim_run(run.id, token: "a", ttl: 10, now: now + 8)
    refute @memory.claim_run(run.id, token: "b", ttl: 10, now: now + 17)
    assert @memory.release_claim(run.id, token: "a")
    assert @memory.claim_run(run.id, token: "b", ttl: 10, now: now + 17)
  end

  def test_expired_claims_can_be_reclaimed
    run = @memory.create_run(question: "Q")
    now = Time.utc(2026, 1, 2)
    @memory.claim_run(run.id, token: "a", ttl: 10, now: now)

    assert_empty @memory.expired_claims(now: now + 9)
    assert_equal [run.id], @memory.expired_claims(now: now + 10)
    assert @memory.claim_run(run.id, token: "b", ttl: 10, now: now + 10)
    assert_empty @memory.expired_claims(now: now + 10)
    assert_raises(KeyError) { @memory.claim_run("missing", token: "a", ttl: 10, now: now) }
  end
end
