# frozen_string_literal: true

module DeepResearch
  class Configuration
    attr_accessor :lead_model, :researcher_model, :classifier_model,
                  :persistence, :thresholds, :budget

    def initialize(lead_model: nil, researcher_model: nil, classifier_model: nil,
                   search: nil, reader: nil, persistence: nil, thresholds: {}, budget: nil)
      @lead_model = lead_model
      @researcher_model = researcher_model
      @classifier_model = classifier_model
      self.search = search
      self.reader = reader
      @persistence = persistence
      @thresholds = thresholds
      @budget = case budget
                when nil then Budget.new
                when Budget then budget
                when Hash then Budget.new(**budget)
                else raise ArgumentError, "budget must be a Budget or Hash"
                end
    end

    def search
      @search ||= Search::RubyLLM.new
    end

    def search=(search)
      @search = validate_adapter(search, Search, :search)
    end

    def reader
      @reader ||= Reader::RubyLLM.new
    end

    def reader=(reader)
      @reader = validate_adapter(reader, Reader, :reader)
    end

    private

    def validate_adapter(value, klass, name)
      return value if value.nil? || value.is_a?(klass)

      raise ConfigurationError, "#{name} must be a #{klass} instance"
    end
  end
end
