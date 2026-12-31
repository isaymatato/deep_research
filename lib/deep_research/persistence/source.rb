# frozen_string_literal: true

module DeepResearch
  module Persistence
    Source = Data.define(:id, :url, :title, :fetched_at)
  end
end
