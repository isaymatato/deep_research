# frozen_string_literal: true

module DeepResearch
  class Search
    class RubyLLM < Search # :nodoc:
      def search(query, limit:)
        response = ::RubyLLM.search(query, limit: limit)
        response.results.map do |result|
          Search::Result.new(
            title: result.title,
            url: result.url,
            snippet: result.snippet,
            published_on: result.published_on
          )
        end
      end
    end
  end
end
