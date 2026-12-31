# frozen_string_literal: true

require "ruby_llm"

require_relative "deep_research/version"
require_relative "deep_research/errors"
require_relative "deep_research/budget"
require_relative "deep_research/configuration"

module DeepResearch
  def self.config
    @config ||= Configuration.new
  end

  def self.configure
    yield config if block_given?
    config
  end
end
