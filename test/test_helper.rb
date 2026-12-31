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

  def stub_ruby_llm(operation, result)
    original = RubyLLM.method(operation)
    calls = []
    without_warnings do
      RubyLLM.define_singleton_method(operation) do |input = nil, **options|
        calls << [input, options]
        result
      end
    end
    yield calls
  ensure
    without_warnings { RubyLLM.define_singleton_method(operation, original) } if original
  end

  def with_ruby_llm_config(overrides)
    config = RubyLLM.config
    previous = overrides.keys.to_h { |key| [key, config.public_send(key)] }
    overrides.each { |key, value| config.public_send("#{key}=", value) }
    yield
  ensure
    previous&.each { |key, value| config.public_send("#{key}=", value) }
  end

  private

  def without_warnings
    verbose = $VERBOSE
    $VERBOSE = nil
    yield
  ensure
    $VERBOSE = verbose
  end
end
