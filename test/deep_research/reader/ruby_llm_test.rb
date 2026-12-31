# frozen_string_literal: true

require "test_helper"

class ReaderRubyLLMTest < DeepResearchTestCase
  def test_maps_page_title_and_markdown
    page = RubyLLM::WebPage.new(
      url: "https://example.com",
      title: "Example",
      markdown: "# Example\n\nBody",
      model: "fetch-model",
      provider: :test
    )

    stub_ruby_llm(:fetch, page) do |calls|
      result = DeepResearch::Reader::RubyLLM.new.read("https://example.com")

      assert_equal({ title: "Example", text: "# Example\n\nBody" }, result)
      assert_equal ["https://example.com", {}], calls.first
    end
  end
end
