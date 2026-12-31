# frozen_string_literal: true

require "test_helper"

class SourceTest < DeepResearchTestCase
  def test_holds_source_fields
    source = DeepResearch::Source.new(id: 1, url: "https://example.com", title: "Example", snapshot_text: "body")

    assert_equal 1, source.id
    assert_equal "https://example.com", source.url
    assert_equal "Example", source.title
    assert_equal "body", source.snapshot_text
  end

  def test_to_h_omits_snapshot_by_default
    source = DeepResearch::Source.new(id: 1, url: "https://example.com", title: "Example", snapshot_text: "body")

    assert_equal({ id: 1, url: "https://example.com", title: "Example" }, source.to_h)
  end

  def test_to_h_can_include_snapshot
    source = DeepResearch::Source.new(id: 1, url: "https://example.com", title: "Example", snapshot_text: "body")

    assert_equal(
      { id: 1, url: "https://example.com", title: "Example", snapshot_text: "body" },
      source.to_h(include_snapshots: true)
    )
  end

  def test_from_h_restores_missing_snapshot_as_nil
    source = DeepResearch::Source.from_h(id: 1, url: "https://example.com", title: "Example")

    assert_nil source.snapshot_text
  end

  def test_from_h_restores_snapshot
    source = DeepResearch::Source.from_h(
      "id" => 1,
      "url" => "https://example.com",
      "title" => "Example",
      "snapshot_text" => "body"
    )

    assert_equal "body", source.snapshot_text
  end
end
