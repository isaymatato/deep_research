# frozen_string_literal: true

require "test_helper"

class ConfigurationTest < DeepResearchTestCase
  def setup
    super
    @previous_config = DeepResearch.config
  end

  def teardown
    DeepResearch.instance_variable_set(:@config, @previous_config)
  end

  def test_configure_yields_and_returns_the_current_config
    result = DeepResearch.configure { |config| config.lead_model = "lead" }

    assert_same DeepResearch.config, result
    assert_equal "lead", DeepResearch.config.lead_model
  end

  def test_builds_budget_from_hash
    config = DeepResearch::Configuration.new(budget: { max_rounds: 2 })

    assert_equal 2, config.budget.max_rounds
  end

  def test_rejects_budget_of_other_types
    assert_raises(ArgumentError) { DeepResearch::Configuration.new(budget: :invalid) }
  end

  def test_rejects_search_and_reader_outside_their_contracts
    search_error = assert_raises(DeepResearch::ConfigurationError) do
      DeepResearch::Configuration.new(search: Object.new)
    end
    assert_equal "search must be a DeepResearch::Search, got Object", search_error.message

    reader_error = assert_raises(DeepResearch::ConfigurationError) do
      DeepResearch::Configuration.new(reader: Object.new)
    end
    assert_equal "reader must be a DeepResearch::Reader, got Object", reader_error.message
  end

  def test_accepts_search_and_reader_subclasses
    search_class = Class.new(DeepResearch::Search)
    reader_class = Class.new(DeepResearch::Reader)
    config = DeepResearch::Configuration.new(search: search_class.new, reader: reader_class.new)

    assert_instance_of search_class, config.search
    assert_instance_of reader_class, config.reader
  end

  def test_defaults_search_and_reader_to_ruby_llm_adapters
    config = DeepResearch::Configuration.new

    assert_instance_of DeepResearch::Search::RubyLLM, config.search
    assert_instance_of DeepResearch::Reader::RubyLLM, config.reader
  end
end
