# frozen_string_literal: true

require "securerandom"

module DeepResearch
  module Persistence
    class Memory
      def initialize
        @runs = {}
        @subtasks = {}
        @sources = Hash.new { |hash, run_id| hash[run_id] = {} }
        @snapshots = {}
        @findings = {}
        @claims = {}
        @next_source_ids = Hash.new(0)
        @mutex = Mutex.new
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

      def add_source(run_id, url:, title: nil)
        fetch_run(run_id)
        normalized = SourceRegistry.normalize_url(url)
        existing = @sources[run_id].values.find { |source| source.url == normalized }
        return existing if existing

        id = (@next_source_ids[run_id] += 1)
        source = Source.new(id: id, url: normalized, title: title, fetched_at: nil)
        @sources[run_id][id] = source
      end

      def source_metadata(run_id)
        fetch_run(run_id)
        @sources[run_id].values.freeze
      end

      def source(run_id, source_id)
        fetch_run(run_id)
        @sources[run_id][source_id]
      end

      def write_snapshot(run_id, source_id, text, fetched_at: Time.now.utc)
        source = fetch_source(run_id, source_id)
        key = [run_id, source_id]
        if @snapshots.key?(key)
          existing = @snapshots.fetch(key)
          return existing if existing == text

          raise ArgumentError, "snapshot already stored for source #{source_id}"
        end

        stored = text.to_s.dup.freeze
        @snapshots[key] = stored
        @sources[run_id][source_id] = source.with(fetched_at: fetched_at)
        stored
      end

      def read_snapshot(run_id, source_id)
        @snapshots[[run_id, source_id]]
      end

      def write_findings(run_id, subtask_id, findings)
        fetch_subtask(run_id, subtask_id)
        key = [run_id, subtask_id]
        if @findings.key?(key)
          existing = @findings.fetch(key)
          return existing if existing == findings

          raise ArgumentError, "findings already stored for subtask #{subtask_id}"
        end

        @findings[key] = findings
      end

      def read_findings(run_id, subtask_id)
        @findings[[run_id, subtask_id]]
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

      def claim_run(run_id, token:, ttl:, now: Time.now.utc)
        @mutex.synchronize do
          fetch_run(run_id)
          claim = @claims[run_id]
          return false if claim && claim[:token] != token && claim[:expires_at] > now

          @claims[run_id] = { token: token, expires_at: now + ttl }
          true
        end
      end

      def release_claim(run_id, token:)
        @mutex.synchronize do
          fetch_run(run_id)
          claim = @claims[run_id]
          return false unless claim && claim[:token] == token

          @claims.delete(run_id)
          true
        end
      end

      def expired_claims(now: Time.now.utc)
        @mutex.synchronize do
          @claims.select { |_run_id, claim| claim[:expires_at] <= now }.keys
        end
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

      def fetch_source(run_id, source_id)
        fetch_run(run_id)
        @sources[run_id].fetch(source_id)
      end

      def fetch_subtask(run_id, subtask_id)
        found = subtask(run_id, subtask_id)
        raise KeyError, "subtask #{subtask_id.inspect} not found for run #{run_id.inspect}" unless found

        found
      end

      def freeze_value(value)
        return value if value.nil? || value.frozen?

        value.dup.freeze
      end
    end
  end
end
