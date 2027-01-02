# frozen_string_literal: true

require "schematist"

module DeepResearch
  module Schemas
    class ScopeSchema < Schematist::Schema
      string :brief
      array :assumptions, of: :string
      array :clarifying_questions, of: :string
    end
  end
end
