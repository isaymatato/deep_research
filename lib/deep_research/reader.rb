# frozen_string_literal: true

module DeepResearch
  class Reader
    def read(url)
      raise NotImplementedError, "#{self.class} must implement #read(url)"
    end
  end
end
