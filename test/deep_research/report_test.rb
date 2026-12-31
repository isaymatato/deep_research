# frozen_string_literal: true

require "json"
require "test_helper"

class ReportTest < DeepResearchTestCase
  def test_to_h_is_lean_by_default
    hash = build_report.to_h

    assert_equal "# Report", hash[:markdown]
    assert_equal :completed, hash[:status]
    assert_equal [{ claim: "c", quote: "q", source_id: 1, verified: true }], hash[:citations]
    assert_equal [{ id: 1, url: "https://example.com", title: "Example" }], hash[:sources]
    assert_equal 0.02, hash[:usage][:cost]
  end

  def test_to_h_can_include_snapshots
    hash = build_report.to_h(include_snapshots: true)

    assert_equal "body", hash[:sources].first[:snapshot_text]
  end

  def test_round_trips_through_json_with_snapshots
    report = build_report
    json = JSON.generate(report.to_h(include_snapshots: true))
    restored = DeepResearch::Report.from_h(JSON.parse(json))

    assert_equal report, restored
    assert_equal :completed, restored.status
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
