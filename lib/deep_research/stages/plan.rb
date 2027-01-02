# frozen_string_literal: true

module DeepResearch
  module Stages
    class Plan
      Section = Data.define(:section, :points) do
        def initialize(section:, points: [])
          super(section: section.to_s, points: Array(points).map(&:to_s).freeze)
        end
      end

      Subtask = Data.define(:objective, :boundaries, :expected_output, :initial_queries) do
        def initialize(objective:, boundaries:, expected_output:, initial_queries: [])
          super(
            objective: objective.to_s,
            boundaries: boundaries.to_s,
            expected_output: expected_output.to_s,
            initial_queries: Array(initial_queries).map(&:to_s).freeze
          )
        end
      end

      Result = Data.define(:outline, :subtasks) do
        def initialize(outline: [], subtasks: [])
          super(outline: Array(outline).freeze, subtasks: Array(subtasks).freeze)
        end
      end

      def initialize(config: DeepResearch.config)
        @config = config
      end

      def call(brief)
        max_subtasks = @config.budget.max_researchers
        data = chat(max_subtasks).ask(user_message(brief, max_subtasks)).parsed
        build_result(data)
      end

      private

      def chat(max_subtasks)
        options = @config.lead_model ? { model: @config.lead_model } : {}
        validator = lambda do |data|
          count = Array(data["subtasks"]).size
          if count > max_subtasks
            "Use at most #{max_subtasks} subtasks; got #{count}."
          elsif count.zero?
            "Provide at least one subtask."
          end
        end

        ::RubyLLM.chat(**options)
                  .with_instructions(Prompts.static("stages/plan"))
                  .with_schema(Schemas::PlanSchema, validate: validator)
      end

      def user_message(brief, max_subtasks)
        "Brief:\n#{brief}\n\nUse at most #{max_subtasks} subtasks. " \
          "Create only as many as the brief actually needs."
      end

      def build_result(data)
        outline = Array(data.fetch("outline")).map do |item|
          Section.new(section: item.fetch("section"), points: item.fetch("points", []))
        end
        subtasks = Array(data.fetch("subtasks")).map do |item|
          Subtask.new(
            objective: item.fetch("objective"),
            boundaries: item.fetch("boundaries"),
            expected_output: item.fetch("expected_output"),
            initial_queries: item.fetch("initial_queries")
          )
        end
        Result.new(outline: outline, subtasks: subtasks)
      end
    end
  end
end
