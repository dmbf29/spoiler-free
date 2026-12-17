module Youtube
  # Value object over a merged playlistItem + video resource from the API.
  # Normalizes the handful of fields the rest of the app cares about.
  class Upload
    attr_reader :raw

    def initialize(video_resource)
      @raw = video_resource
    end

    def youtube_video_id
      raw["id"]
    end

    def channel_id
      raw.dig("snippet", "channelId")
    end

    def title
      # Some titles arrive HTML-escaped ("Alabama A&amp;M").
      CGI.unescapeHTML(raw.dig("snippet", "title").to_s)
    end

    def description
      raw.dig("snippet", "description").to_s
    end

    def published_at
      value = raw.dig("snippet", "publishedAt")
      Time.zone.parse(value) if value.present?
    end

    # ISO 8601 duration ("PT8M32S") -> seconds.
    def duration_seconds
      iso = raw.dig("contentDetails", "duration")
      return if iso.blank?

      ActiveSupport::Duration.parse(iso).to_i
    rescue ArgumentError
      nil
    end

    # The raw regionRestriction hash ({ "allowed" => [...] } / { "blocked" => [...] })
    # or nil. Country codes are ISO 3166-1 alpha-2.
    def region_restriction
      raw.dig("contentDetails", "regionRestriction")
    end

    def region_restricted?
      region_restriction.present?
    end

    def embeddable?
      # Absent means embeddable by default.
      raw.dig("status", "embeddable") != false
    end
  end
end
