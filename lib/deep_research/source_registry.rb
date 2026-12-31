# frozen_string_literal: true

require "uri"

module DeepResearch
  class SourceRegistry # :nodoc:
    Entry = Data.define(:id, :url, :title, :fetched_at, :snapshot_text)

    def self.normalize_url(url)
      uri = URI.parse(url.to_s.strip)
      raise ArgumentError, "source URL must be http(s): #{url.inspect}" unless uri.is_a?(URI::HTTP) && uri.host

      uri.scheme = uri.scheme.downcase
      uri.host = uri.host.downcase
      uri.port = nil if uri.port == uri.default_port
      uri.fragment = nil
      uri.path = "/" if uri.path.empty?
      uri.to_s
    rescue URI::InvalidURIError
      raise ArgumentError, "invalid source URL: #{url.inspect}"
    end

    def initialize
      @entries = {}
      @ids_by_url = {}
      @next_id = 0
    end

    def register(url:, title: nil)
      normalized = normalize_url(url)
      existing_id = @ids_by_url[normalized]
      return find(existing_id) if existing_id

      id = (@next_id += 1)
      entry = Entry.new(id: id, url: normalized, title: title, fetched_at: nil, snapshot_text: nil)
      @entries[id] = entry
      @ids_by_url[normalized] = id
      entry
    end

    def find(id)
      @entries[id]
    end

    def snapshot(id, text, fetched_at: Time.now.utc)
      entry = @entries.fetch(id)
      raise ArgumentError, "snapshot already stored for source #{id}" unless entry.snapshot_text.nil?

      updated = entry.with(snapshot_text: text, fetched_at: fetched_at)
      @entries[id] = updated
      updated
    end

    def source(id)
      entry = @entries.fetch(id)
      Source.new(id: entry.id, url: entry.url, title: entry.title, snapshot_text: entry.snapshot_text)
    end

    private

    def normalize_url(url)
      self.class.normalize_url(url)
    end
  end
end
