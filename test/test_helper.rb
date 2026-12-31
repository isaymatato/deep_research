# frozen_string_literal: true

require "bundler/setup"
require "minitest/autorun"
require "ruby_llm/test_helper"
require "deep_research"

class DeepResearchTestCase < Minitest::Test
  include RubyLLM::TestHelper

  def setup
    prevent_stray_requests
  end
end
