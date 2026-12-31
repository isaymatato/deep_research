# frozen_string_literal: true

module DeepResearch
  Source = Data.define(:id, :url, :title, :snapshot_text) do
    def to_h(include_snapshots: false)
      include_snapshots ? super() : super().except(:snapshot_text)
    end

    def self.from_h(hash)
      attrs = hash.transform_keys(&:to_sym)
      new(
        id: attrs.fetch(:id),
        url: attrs.fetch(:url),
        title: attrs.fetch(:title),
        snapshot_text: attrs[:snapshot_text]
      )
    end
  end
end
