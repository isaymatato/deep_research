# frozen_string_literal: true

module DeepResearch
  module Persistence
    Run = Data.define(:id, :question, :clarifications, :status, :brief, :outline, :cursor, :usage)
  end
end
