# frozen_string_literal: true

require "ruby_llm"

require_relative "deep_research/version"
require_relative "deep_research/errors"
require_relative "deep_research/budget"
require_relative "deep_research/search"
require_relative "deep_research/reader"
require_relative "deep_research/search/ruby_llm"
require_relative "deep_research/reader/ruby_llm"
require_relative "deep_research/configuration"
require_relative "deep_research/citation"
require_relative "deep_research/source"
require_relative "deep_research/source_registry"
require_relative "deep_research/usage"
require_relative "deep_research/report"
require_relative "deep_research/persistence/run"
require_relative "deep_research/persistence/subtask"
require_relative "deep_research/persistence/source"
require_relative "deep_research/persistence/findings"
require_relative "deep_research/persistence/memory"

module DeepResearch
  def self.config
    @config ||= Configuration.new
  end

  def self.configure
    yield config if block_given?
    config
  end
end
