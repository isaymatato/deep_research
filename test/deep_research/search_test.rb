# frozen_string_literal: true

require "test_helper"

class SearchTest < DeepResearchTestCase
  def test_base_search_requires_implementation
    error = assert_raises(NotImplementedError) do
      DeepResearch::Search.new.search("ruby", limit: 5)
    end

    assert_includes error.message, "must implement #search(query, limit:)"
  end
end
