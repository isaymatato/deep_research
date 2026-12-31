# frozen_string_literal: true

require_relative "search/result"

module DeepResearch
  class Search
    def search(query, limit:)
      raise NotImplementedError, "#{self.class} must implement #search(query, limit:)"
    end
  end
end
