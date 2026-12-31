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

  def test_defaults
    config = DeepResearch::Configuration.new

    assert_nil config.lead_model
    assert_nil config.researcher_model
    assert_nil config.classifier_model
    assert_nil config.search
    assert_nil config.reader
    assert_nil config.persistence
    assert_equal({}, config.thresholds)
  end

  def test_accepts_settings
    search = Object.new
    reader = Object.new
    persistence = Object.new
    config = DeepResearch::Configuration.new(
      lead_model: "lead",
      researcher_model: "researcher",
      classifier_model: "classifier",
      search: search,
      reader: reader,
      persistence: persistence,
      thresholds: { scope: 0.9 }
    )

    assert_equal "lead", config.lead_model
    assert_equal "researcher", config.researcher_model
    assert_equal "classifier", config.classifier_model
    assert_same search, config.search
    assert_same reader, config.reader
    assert_same persistence, config.persistence
    assert_equal({ scope: 0.9 }, config.thresholds)
  end

  def test_configure_yields_and_returns_the_current_config
    result = DeepResearch.configure do |config|
      config.lead_model = "lead"
      config.classifier_model = "classifier"
    end

    assert_same DeepResearch.config, result
    assert_equal "lead", DeepResearch.config.lead_model
    assert_equal "classifier", DeepResearch.config.classifier_model
  end

  def test_configure_without_block_returns_config
    assert_same DeepResearch.config, DeepResearch.configure
  end

  def test_configuration_error_is_an_error
    assert_operator DeepResearch::ConfigurationError, :<, DeepResearch::Error
  end
end
