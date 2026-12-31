# frozen_string_literal: true

require "test_helper"

class SourceRegistryTest < DeepResearchTestCase
  def test_normalizes_dedupes_and_assigns_stable_ids
    registry = DeepResearch::SourceRegistry.new
    first = registry.register(url: "HTTP://Example.COM:80/a?x=1#frag", title: "Example")
    duplicate = registry.register(url: "http://example.com/a?x=1", title: "Duplicate")
    distinct = ["https://example.com", "https://example.com/a/", "https://example.com/a?x=2"]
      .map { |url| registry.register(url: url) }

    assert_equal "http://example.com/a?x=1", first.url
    assert_equal 1, duplicate.id
    assert_equal [1, 2, 3, 4], [first, *distinct].map(&:id)
    assert_equal "https://example.com/", distinct.first.url
  end

  def test_rejects_non_http_urls
    registry = DeepResearch::SourceRegistry.new

    assert_raises(ArgumentError) { registry.register(url: "ftp://example.com/file") }
    assert_raises(ArgumentError) { registry.register(url: "not a url") }
  end

  def test_finds_entries_and_projects_sources
    registry = DeepResearch::SourceRegistry.new
    entry = registry.register(url: "https://example.com", title: "Example")
    expected = DeepResearch::Source.new(id: 1, url: "https://example.com/", title: "Example", snapshot_text: nil)

    assert_equal entry, registry.find(entry.id)
    assert_nil registry.find(999)
    assert_equal expected, registry.source(entry.id)
    assert_raises(KeyError) { registry.source(999) }
  end

  def test_stores_snapshot_once
    registry = DeepResearch::SourceRegistry.new
    entry = registry.register(url: "https://example.com", title: "Example")
    fetched_at = Time.utc(2026, 1, 2, 3, 4, 5)

    updated = registry.snapshot(entry.id, "# Body", fetched_at: fetched_at)

    assert_equal "# Body", updated.snapshot_text
    assert_equal fetched_at, updated.fetched_at
    assert_equal "# Body", registry.source(entry.id).snapshot_text
    assert_raises(ArgumentError) { registry.snapshot(entry.id, "different") }
    assert_raises(KeyError) { registry.snapshot(999, "missing") }
  end
end
