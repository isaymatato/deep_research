# frozen_string_literal: true

require "test_helper"

class SourceRegistryTest < DeepResearchTestCase
  def test_registers_normalized_urls_with_stable_ids
    registry = DeepResearch::SourceRegistry.new

    first = registry.register(url: "HTTP://Example.COM:80/a?x=1#frag", title: "Example")
    duplicate = registry.register(url: "http://example.com/a?x=1", title: "Duplicate")
    second = registry.register(url: "https://example.com/", title: "Other")

    assert_equal 1, first.id
    assert_equal "http://example.com/a?x=1", first.url
    assert_equal first.id, duplicate.id
    assert_equal 2, second.id
    assert_equal "https://example.com/", second.url
  end

  def test_distinguishes_query_and_trailing_slash_paths
    registry = DeepResearch::SourceRegistry.new

    first = registry.register(url: "https://example.com/a?x=1")
    second = registry.register(url: "https://example.com/a?x=2")
    third = registry.register(url: "https://example.com/a/")

    assert_equal [1, 2, 3], [first.id, second.id, third.id]
  end

  def test_rejects_non_http_urls
    registry = DeepResearch::SourceRegistry.new

    assert_raises(ArgumentError) { registry.register(url: "ftp://example.com/file") }
    assert_raises(ArgumentError) { registry.register(url: "not a url") }
  end

  def test_finds_entries_and_projects_sources
    registry = DeepResearch::SourceRegistry.new
    entry = registry.register(url: "https://example.com", title: "Example")

    assert_equal entry, registry.find(entry.id)
    assert_nil registry.find(999)
    assert_equal(
      DeepResearch::Source.new(id: 1, url: "https://example.com/", title: "Example", snapshot_text: nil),
      registry.source(entry.id)
    )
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
