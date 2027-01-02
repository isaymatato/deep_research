# frozen_string_literal: true

require_relative "lib/deep_research/version"

Gem::Specification.new do |spec|
  spec.name          = "deep_research"
  spec.version       = DeepResearch::VERSION
  spec.authors       = ["Mateo Williford"]
  spec.email         = ["mateowilliford@gmail.com"]

  spec.summary       = "Deep research reports for RubyLLM."
  spec.description   = "Give DeepResearch a question and get back a report with verified citations. " \
                       "Persistence-agnostic, plug-and-play, built on RubyLLM's agents, tools and structured output."
  spec.homepage      = "https://github.com/isaymatato/deep_research"
  spec.license       = "MIT"
  spec.required_ruby_version = ">= 3.3.0"

  spec.add_dependency "ruby_llm", "~> 2.3"
  spec.add_dependency "schematist", "~> 1.1"

  spec.metadata = {
    "homepage_uri"          => spec.homepage,
    "source_code_uri"       => spec.homepage,
    "changelog_uri"         => "#{spec.homepage}/blob/main/CHANGELOG.md",
    "allowed_push_host"     => "https://rubygems.org",
    "rubygems_mfa_required" => "true"
  }

  spec.files         = Dir["lib/**/*", "CHANGELOG.md", "LICENSE.txt", "README.md"]
  spec.require_paths = ["lib"]
end
