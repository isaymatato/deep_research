# frozen_string_literal: true

require "test_helper"

class CitationTest < DeepResearchTestCase
  def test_from_h_accepts_string_keys
    citation = DeepResearch::Citation.from_h(
      "claim" => "c",
      "quote" => "q",
      "source_id" => 1,
      "verified" => true
    )

    assert_equal DeepResearch::Citation.new(claim: "c", quote: "q", source_id: 1, verified: true), citation
  end
end
