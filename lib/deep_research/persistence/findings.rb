# frozen_string_literal: true

module DeepResearch
  module Persistence
    Claim = Data.define(:claim, :quote, :source_id)

    Findings = Data.define(:claims, :open_questions) do
      def initialize(claims: [], open_questions: [])
        super(claims: Array(claims).freeze, open_questions: Array(open_questions).freeze)
      end
    end
  end
end
