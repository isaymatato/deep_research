# frozen_string_literal: true

require "test_helper"

class DeepResearchTest < DeepResearchTestCase
  def test_has_a_version
    assert_match(/\A\d+\.\d+\.\d+\z/, DeepResearch::VERSION)
  end

  def test_error_inherits_from_standard_error
    assert_operator DeepResearch::Error, :<, StandardError
  end

  def test_test_case_includes_ruby_llm_test_helper
    assert_includes DeepResearchTestCase.ancestors, RubyLLM::TestHelper
  end
end
