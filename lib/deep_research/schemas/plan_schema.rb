# frozen_string_literal: true

require "schematist"

module DeepResearch
  module Schemas
    class PlanSchema < Schematist::Schema
      array :outline, min_items: 1 do
        object do
          string :section
          array :points, of: :string
        end
      end

      array :subtasks, min_items: 1 do
        object do
          string :objective
          string :boundaries
          string :expected_output
          array :initial_queries, min_items: 1, of: :string
        end
      end
    end
  end
end
