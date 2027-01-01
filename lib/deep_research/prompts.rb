# frozen_string_literal: true

require "pathname"

module DeepResearch
  module Prompts
    ROOT = Pathname.new(File.expand_path("prompts", __dir__)).freeze

    RubyLLM::Prompt.roots << ROOT

    class << self
      def render(name, **locals)
        RubyLLM::Prompt.render(name, **locals)
      end

      def static(name)
        @static ||= {}
        @static[name.to_s] ||= render(name).freeze
      end

      def reset!
        @static = {}
      end
    end
  end
end
