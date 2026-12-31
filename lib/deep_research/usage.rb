# frozen_string_literal: true

module DeepResearch
  Usage = Data.define(:tokens_in, :tokens_out, :search_units, :cost, :seconds) do
    def self.from_h(hash)
      attrs = hash.transform_keys(&:to_sym)
      new(
        tokens_in: attrs.fetch(:tokens_in),
        tokens_out: attrs.fetch(:tokens_out),
        search_units: attrs.fetch(:search_units),
        cost: attrs.fetch(:cost),
        seconds: attrs.fetch(:seconds)
      )
    end
  end
end
