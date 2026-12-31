# frozen_string_literal: true

require "test_helper"

class ReaderRubyLLMTest < DeepResearchTestCase
  def test_maps_page_title_and_markdown
    page = RubyLLM::WebPage.new(
      url: "https://example.com",
      title: "Example",
      markdown: "# Example\n\nBody",
      model: "fetch-model",
      provider: :deepseek
    )

    with_ruby_llm_config(fetch_config(default_fetch_provider: :deepseek)) do
      stub_ruby_llm(:fetch, page) do |calls|
        result = DeepResearch::Reader::RubyLLM.new.read("https://example.com")

        assert_equal({ title: "Example", text: "# Example\n\nBody" }, result)
        assert_equal ["https://example.com", { provider: :deepseek }], calls.first
      end
    end
  end

  def test_default_fetch_provider_wins_over_configured_keys
    with_ruby_llm_config(fetch_config(default_fetch_provider: :zai, deepseek_api_key: "key")) do
      stub_ruby_llm(:fetch, web_page) do |calls|
        DeepResearch::Reader::RubyLLM.new.read("https://example.com")

        assert_equal :zai, calls.first.last[:provider]
      end
    end
  end

  def test_skips_perplexity_and_picks_a_fetch_capable_provider
    with_ruby_llm_config(fetch_config(perplexity_api_key: "key", deepseek_api_key: "key")) do
      stub_ruby_llm(:fetch, web_page) do |calls|
        DeepResearch::Reader::RubyLLM.new.read("https://example.com")

        assert_equal :deepseek, calls.first.last[:provider]
      end
    end
  end

  def test_raises_configuration_error_when_no_fetch_provider_is_configured
    with_ruby_llm_config(fetch_config(perplexity_api_key: "key")) do
      error = assert_raises(DeepResearch::ConfigurationError) do
        DeepResearch::Reader::RubyLLM.new.read("https://example.com")
      end

      assert_includes error.message, "deepseek"
      assert_includes error.message, "DeepResearch::Reader"
      refute_includes error.message, "perplexity"
    end
  end

  private

  def fetch_config(**overrides)
    keys = %i[perplexity_api_key deepseek_api_key moonshot_api_key zai_api_key ollama_cloud_api_key]
    keys.to_h { |key| [key, nil] }.merge(default_fetch_provider: nil).merge(overrides)
  end

  def web_page
    RubyLLM::WebPage.new(
      url: "https://example.com",
      title: "Example",
      markdown: "Body",
      model: "fetch-model",
      provider: :deepseek
    )
  end
end
