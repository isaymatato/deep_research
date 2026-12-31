# frozen_string_literal: true

require "date"
require "test_helper"

class SearchRubyLLMTest < DeepResearchTestCase
  def test_maps_web_sources_to_results
    source = RubyLLM::WebSource.new(
      url: "https://example.com", title: "Example", snippet: "Snippet", published_on: Date.new(2026, 1, 2)
    )
    response = RubyLLM::WebSearch.new(results: [source], model: "search-model", provider: :test)
    expected = DeepResearch::Search::Result.new(
      title: "Example", url: "https://example.com", snippet: "Snippet", published_on: Date.new(2026, 1, 2)
    )

    stub_ruby_llm(:search, response) do |calls|
      assert_equal [expected], DeepResearch::Search::RubyLLM.new.search("ruby", limit: 3)
      assert_equal ["ruby", { limit: 3 }], calls.first
    end
  end
end
