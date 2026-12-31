# frozen_string_literal: true

require "test_helper"

class SourceTest < DeepResearchTestCase
  def setup
    super
    @source = DeepResearch::Source.new(
      id: 1,
      url: "https://example.com",
      title: "Example",
      snapshot_text: "body"
    )
  end

  def test_to_h_omits_snapshot_by_default_and_includes_it_on_request
    assert_equal(
      { id: 1, url: "https://example.com", title: "Example" },
      @source.to_h
    )
    assert_equal(
      { id: 1, url: "https://example.com", title: "Example", snapshot_text: "body" },
      @source.to_h(include_snapshots: true)
    )
  end

  def test_from_h_restores_missing_snapshot_as_nil
    source = DeepResearch::Source.from_h(id: 1, url: "https://example.com", title: "Example")

    assert_nil source.snapshot_text
  end
end
