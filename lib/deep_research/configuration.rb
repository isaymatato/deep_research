# frozen_string_literal: true

module DeepResearch
  class Configuration
    attr_accessor :lead_model, :researcher_model, :classifier_model,
                  :search, :reader, :persistence, :thresholds, :budget

    def initialize(lead_model: nil, researcher_model: nil, classifier_model: nil,
                   search: nil, reader: nil, persistence: nil, thresholds: {}, budget: nil)
      @lead_model = lead_model
      @researcher_model = researcher_model
      @classifier_model = classifier_model
      @search = search
      @reader = reader
      @persistence = persistence
      @thresholds = thresholds
      @budget = case budget
                when nil then Budget.new
                when Budget then budget
                when Hash then Budget.new(**budget)
                else raise ArgumentError, "budget must be a Budget or Hash"
                end
    end
  end
end
