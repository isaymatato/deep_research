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
    response = RubyLLM::WebSearch.new(results: [source], model: "search-model", provider: :perplexity)

    with_ruby_llm_config(search_config(default_search_provider: :perplexity)) do
      stub_ruby_llm(:search, response) do |calls|
        results = DeepResearch::Search::RubyLLM.new.search("ruby", limit: 3)

        assert_equal 1, results.size
        assert_equal "Example", results.first.title
        assert_equal "https://example.com", results.first.url
        assert_equal "Snippet", results.first.snippet
        assert_equal Date.new(2026, 1, 2), results.first.published_on
        assert_equal ["ruby", { limit: 3, provider: :perplexity }], calls.first
      end
    end
  end

  def test_default_provider_wins_over_configured_keys
    with_ruby_llm_config(search_config(default_search_provider: :moonshot, perplexity_api_key: "key")) do
      stub_ruby_llm(:search, empty_search) do |calls|
        DeepResearch::Search::RubyLLM.new.search("ruby", limit: 1)

        assert_equal :moonshot, calls.first.last[:provider]
      end
    end
  end

  def test_picks_first_configured_search_provider_when_default_unset
    with_ruby_llm_config(search_config(moonshot_api_key: "key", zai_api_key: "key")) do
      stub_ruby_llm(:search, empty_search) do |calls|
        DeepResearch::Search::RubyLLM.new.search("ruby", limit: 1)

        assert_equal :moonshot, calls.first.last[:provider]
      end
    end
  end

  def test_raises_configuration_error_when_no_search_provider_is_configured
    with_ruby_llm_config(search_config) do
      error = assert_raises(DeepResearch::ConfigurationError) do
        DeepResearch::Search::RubyLLM.new.search("ruby", limit: 1)
      end

      assert_includes error.message, "perplexity"
      assert_includes error.message, "DeepResearch::Search"
    end
  end

  private

  def search_config(**overrides)
    keys = %i[perplexity_api_key deepseek_api_key moonshot_api_key zai_api_key ollama_cloud_api_key]
    keys.to_h { |key| [key, nil] }.merge(default_search_provider: nil).merge(overrides)
  end

  def empty_search
    RubyLLM::WebSearch.new(results: [], model: "search-model", provider: :deepseek)
  end
end
