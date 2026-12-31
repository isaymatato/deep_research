# frozen_string_literal: true

module DeepResearch
  class Configuration
    attr_accessor :lead_model, :researcher_model, :classifier_model,
                  :search, :reader, :persistence, :thresholds

    def initialize(lead_model: nil, researcher_model: nil, classifier_model: nil,
                   search: nil, reader: nil, persistence: nil, thresholds: {})
      @lead_model = lead_model
      @researcher_model = researcher_model
      @classifier_model = classifier_model
      @search = search
      @reader = reader
      @persistence = persistence
      @thresholds = thresholds
    end
  end
end
