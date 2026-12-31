# frozen_string_literal: true

require "json"
require "test_helper"

class ReportTest < DeepResearchTestCase
  def test_holds_report_fields
    report = build_report

    assert_equal "# Report", report.markdown
    assert_equal :completed, report.status
    assert_equal 1, report.citations.size
    assert_equal 1, report.sources.size
    assert_equal 0.02, report.usage.cost
  end

  def test_to_h_is_lean_by_default
    hash = build_report.to_h

    assert_equal "# Report", hash[:markdown]
    assert_equal :completed, hash[:status]
    assert_equal(
      [{ claim: "c", quote: "q", source_id: 1, verified: true }],
      hash[:citations]
    )
    assert_equal(
      [{ id: 1, url: "https://example.com", title: "Example" }],
      hash[:sources]
    )
    assert_equal(
      { tokens_in: 100, tokens_out: 50, search_units: 2, cost: 0.02, seconds: 1.5 },
      hash[:usage]
    )
  end

  def test_to_h_can_include_snapshots
    hash = build_report.to_h(include_snapshots: true)

    assert_equal "body", hash[:sources].first[:snapshot_text]
  end

  def test_to_h_is_json_ready
    json = JSON.generate(build_report.to_h)
    parsed = JSON.parse(json)

    assert_equal "c", parsed.dig("citations", 0, "claim")
    assert_nil parsed.dig("sources", 0, "snapshot_text")
  end

  def test_from_h_round_trips_json_with_snapshots
    report = build_report
    json = JSON.generate(report.to_h(include_snapshots: true))
    restored = DeepResearch::Report.from_h(JSON.parse(json))

    assert_equal report, restored
  end

  def test_from_h_accepts_existing_value_objects
    report = build_report

    assert_equal report, DeepResearch::Report.from_h(report.to_h(include_snapshots: true))
  end

  private

  def build_report
    DeepResearch::Report.new(
      markdown: "# Report",
      citations: [
        DeepResearch::Citation.new(claim: "c", quote: "q", source_id: 1, verified: true)
      ],
      sources: [
        DeepResearch::Source.new(id: 1, url: "https://example.com", title: "Example", snapshot_text: "body")
      ],
      usage: DeepResearch::Usage.new(tokens_in: 100, tokens_out: 50, search_units: 2, cost: 0.02, seconds: 1.5),
      status: :completed
    )
  end
end
