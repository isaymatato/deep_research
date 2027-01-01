# frozen_string_literal: true

module DeepResearch
  module Stages
    class Scope
      Result = Data.define(:brief, :assumptions, :clarifying_questions) do
        def initialize(brief:, assumptions: [], clarifying_questions: [])
          super(
            brief: brief,
            assumptions: Array(assumptions).map(&:to_s).freeze,
            clarifying_questions: Array(clarifying_questions).map(&:to_s).freeze
          )
        end
      end

      SCHEMA = {
        type: "object",
        properties: {
          brief: { type: "string" },
          assumptions: { type: "array", items: { type: "string" } },
          clarifying_questions: { type: "array", items: { type: "string" } }
        },
        required: %w[brief assumptions clarifying_questions],
        additionalProperties: false
      }.freeze

      def initialize(config: DeepResearch.config, judge: Judges::Scope)
        @config = config
        @judge = judge
      end

      def call(question, clarifications: {})
        clarifications = clarifications.to_h
        if clarifications.empty? && self_contained?(question)
          Result.new(brief: question)
        else
          rewrite(question, clarifications)
        end
      end

      private

      def self_contained?(question)
        answer = @judge.judge(question, model: @config.classifier_model).fetch(:scope)
        answer.is_a?(RubyLLM::Choice) && answer.choice == :self_contained
      rescue RubyLLM::Error
        false
      end

      def rewrite(question, clarifications)
        response = chat.ask(user_message(question, clarifications)).parsed
        Result.new(
          brief: response.fetch("brief"),
          assumptions: response.fetch("assumptions", []),
          clarifying_questions: response.fetch("clarifying_questions", [])
        )
      end

      def chat
        options = @config.lead_model ? { model: @config.lead_model } : {}
        ::RubyLLM.chat(**options)
                  .with_instructions(Prompts.static("stages/scope"))
                  .with_schema(SCHEMA)
      end

      def user_message(question, clarifications)
        return question if clarifications.empty?

        lines = ["Question:", question, "", "Clarifications:"]
        clarifications.each { |prompt, answer| lines << "- #{prompt} #{answer}" }
        lines.join("\n")
      end
    end
  end
end
