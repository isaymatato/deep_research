# frozen_string_literal: true

module DeepResearch
  Citation = Data.define(:claim, :quote, :source_id, :verified) do
    def self.from_h(hash)
      attrs = hash.transform_keys(&:to_sym)
      new(
        claim: attrs.fetch(:claim),
        quote: attrs.fetch(:quote),
        source_id: attrs.fetch(:source_id),
        verified: attrs.fetch(:verified)
      )
    end
  end
end
