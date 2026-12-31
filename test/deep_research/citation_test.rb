# frozen_string_literal: true

require "test_helper"

class CitationTest < DeepResearchTestCase
  def test_holds_claim_quote_source_and_verification
    citation = DeepResearch::Citation.new(
      claim: "Ractors share nothing.",
      quote: "Ractors do not share objects.",
      source_id: 2,
      verified: true
    )

    assert_equal "Ractors share nothing.", citation.claim
    assert_equal "Ractors do not share objects.", citation.quote
    assert_equal 2, citation.source_id
    assert citation.verified
  end

  def test_is_immutable
    citation = DeepResearch::Citation.new(claim: "c", quote: "q", source_id: 1, verified: false)

    assert_raises(NoMethodError) { citation.verified = true }
  end

  def test_to_h_and_from_h_round_trip
    citation = DeepResearch::Citation.new(claim: "c", quote: "q", source_id: 1, verified: true)
    hash = citation.to_h

    assert_equal({ claim: "c", quote: "q", source_id: 1, verified: true }, hash)
    assert_equal citation, DeepResearch::Citation.from_h(hash)
    assert_equal citation, DeepResearch::Citation.from_h("claim" => "c", "quote" => "q", "source_id" => 1, "verified" => true)
  end
end
