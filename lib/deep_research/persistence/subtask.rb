# frozen_string_literal: true

module DeepResearch
  module Persistence
    Subtask = Data.define(:id, :objective, :boundaries, :expected_output, :initial_queries)
  end
end
