# frozen_string_literal: true

require "date"
require "test_helper"

class SearchRubyLLMTest < DeepResearchTestCase
  def test_maps_web_sources_to_results
    source = RubyLLM::WebSource.new(
      url: "https://example.com",
      title: "Example",
      snippet: "Snippet",
      published_on: Date.new(2026, 1, 2)
    )
    response = RubyLLM::WebSearch.new(results: [source], model: "search-model", provider: :test)

    stub_ruby_llm(:search, response) do |calls|
      results = DeepResearch::Search::RubyLLM.new.search("ruby", limit: 3)

      assert_equal 1, results.size
      assert_equal "Example", results.first.title
      assert_equal "https://example.com", results.first.url
      assert_equal "Snippet", results.first.snippet
      assert_equal Date.new(2026, 1, 2), results.first.published_on
      assert_equal ["ruby", { limit: 3 }], calls.first
    end
  end
end
