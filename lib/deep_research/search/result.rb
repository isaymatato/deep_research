# frozen_string_literal: true

module DeepResearch
  class Search
    Result = Data.define(:title, :url, :snippet, :published_on)
  end
end
