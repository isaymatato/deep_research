# frozen_string_literal: true

module DeepResearch
  Report = Data.define(:markdown, :citations, :sources, :usage, :status) do
    def to_h(include_snapshots: false)
      {
        markdown: markdown,
        citations: citations.map(&:to_h),
        sources: sources.map { |source| source.to_h(include_snapshots: include_snapshots) },
        usage: usage.to_h,
        status: status
      }
    end

    def self.from_h(hash)
      attrs = hash.transform_keys(&:to_sym)
      status = attrs.fetch(:status)

      new(
        markdown: attrs.fetch(:markdown),
        citations: Array(attrs.fetch(:citations)).map { |item| coerce(item, Citation) },
        sources: Array(attrs.fetch(:sources)).map { |item| coerce(item, Source) },
        usage: coerce(attrs.fetch(:usage), Usage),
        status: status.is_a?(String) ? status.to_sym : status
      )
    end

    def self.coerce(value, klass)
      value.is_a?(klass) ? value : klass.from_h(value)
    end
    private_class_method :coerce
  end
end
