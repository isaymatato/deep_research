# frozen_string_literal: true

require "securerandom"

module DeepResearch
  module Persistence
    class Memory
      def initialize
        @runs = {}
        @subtasks = {}
      end

      def create_run(question:, clarifications: {})
        id = SecureRandom.uuid
        run = Run.new(
          id: id,
          question: question,
          clarifications: (clarifications || {}).dup.freeze,
          status: :pending,
          brief: nil,
          outline: nil,
          cursor: nil,
          usage: Usage.new(tokens_in: 0, tokens_out: 0, search_units: 0, cost: 0.0, seconds: 0.0)
        )
        @runs[id] = run
        run
      end

      def load_run(id)
        @runs[id]
      end

      def save_brief(run_id, brief)
        update_run(run_id, brief: brief)
      end

      def save_plan(run_id, outline:, subtasks:)
        update_run(run_id, outline: freeze_value(outline))
        saved = subtasks.each_with_index.map do |attributes, index|
          attributes = attributes.transform_keys(&:to_sym)
          Subtask.new(
            id: index + 1,
            objective: attributes.fetch(:objective),
            boundaries: attributes[:boundaries],
            expected_output: attributes[:expected_output],
            initial_queries: Array(attributes[:initial_queries]).freeze
          )
        end
        @subtasks[run_id] = saved.freeze
        saved
      end

      def subtasks_for(run_id)
        fetch_run(run_id)
        @subtasks.fetch(run_id, [].freeze)
      end

      def subtask(run_id, subtask_id)
        subtasks_for(run_id).find { |item| item.id == subtask_id }
      end

      def update_status(run_id, status)
        update_run(run_id, status: status)
      end

      def update_cursor(run_id, cursor)
        update_run(run_id, cursor: cursor)
      end

      def save_usage(run_id, usage)
        update_run(run_id, usage: usage)
      end

      private

      def update_run(run_id, **changes)
        updated = fetch_run(run_id).with(**changes)
        @runs[run_id] = updated
        updated
      end

      def fetch_run(run_id)
        @runs.fetch(run_id)
      end

      def freeze_value(value)
        return value if value.nil? || value.frozen?

        value.dup.freeze
      end
    end
  end
end
