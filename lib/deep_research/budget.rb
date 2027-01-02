# frozen_string_literal: true

module DeepResearch
  class Budget
    DEFAULTS = {
      max_rounds: 3,
      max_researchers: 5,
      max_tool_calls_per_researcher: 12,
      max_sources: 30,
      max_tokens: nil,
      max_cost: nil,
      max_seconds: 600
    }.freeze

    USAGE_KEYS = {
      max_rounds: :rounds,
      max_researchers: :researchers,
      max_tool_calls_per_researcher: :tool_calls,
      max_sources: :sources,
      max_tokens: :tokens,
      max_cost: :cost,
      max_seconds: :seconds
    }.freeze

    attr_accessor(*DEFAULTS.keys)

    def initialize(**overrides)
      unknown = overrides.keys - DEFAULTS.keys
      raise ArgumentError, "unknown budget keys: #{unknown.join(", ")}" if unknown.any?

      DEFAULTS.merge(overrides).each do |name, value|
        public_send("#{name}=", value)
      end
    end

    def exhausted?(used = {})
      usage = used.transform_keys(&:to_sym)
      USAGE_KEYS.any? do |cap_name, usage_key|
        cap = public_send(cap_name)
        next false if cap.nil?

        (usage.fetch(usage_key, 0) || 0).to_f >= cap
      end
    end

    def remaining?(used = {})
      !exhausted?(used)
    end

    def to_h
      DEFAULTS.keys.to_h { |name| [name, public_send(name)] }
    end
  end
end
