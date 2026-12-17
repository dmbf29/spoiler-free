module Api
  module V1
    class GamesController < Api::BaseController
      # Saturday games are still "this week" on Sunday/Monday, so the default
      # week is the one holding the first game that kicked off in this window.
      CURRENT_WEEK_LOOKBACK = 36.hours
      # Stands in for a week number: every bowl and playoff game in one list.
      BOWLS = "bowls".freeze

      # GET /api/v1/games
      # ?competition=<slug> (default college-football) &season=<year> &week=<n|bowls>
      # Without season/week, returns the current week. Response:
      # { season:, week:, weeks: [<n>, ..., "bowls"], games: [...] } — games chronological.
      def index
        competition = Competition.active.find_by!(slug: params.fetch(:competition, "college-football"))
        scope = competition.games.where(season_type: [Espn::Client::REGULAR_SEASON, Espn::Client::POSTSEASON])
        season, week = season_and_week(scope)

        games = week_scope(scope, season, week).chronological.includes(:home_team, :away_team, videos: :channel)

        render json: { season: season, week: week, weeks: weeks(scope, season), games: GameSerializer.list(games) }
      end

      private

      def week_scope(scope, season, week)
        return scope.where(season: season, season_type: Espn::Client::POSTSEASON) if week == BOWLS

        scope.for_week(season, week)
      end

      # Regular-season week numbers, then "bowls" once any are scheduled.
      def weeks(scope, season)
        in_season = scope.where(season: season)
        weeks = in_season.where(season_type: Espn::Client::REGULAR_SEASON).distinct.order(:week).pluck(:week)
        weeks << BOWLS if in_season.exists?(season_type: Espn::Client::POSTSEASON)
        weeks
      end

      def season_and_week(scope)
        if params[:week].present?
          season = params[:season].presence&.to_i || scope.maximum(:season)
          return [season, params[:week] == BOWLS ? BOWLS : params[:week].to_i]
        end

        anchor = scope.where(kickoff_at: CURRENT_WEEK_LOOKBACK.ago..).chronological.first ||
                 scope.chronological.last
        return [nil, nil] unless anchor

        [anchor.season, anchor.season_type == Espn::Client::POSTSEASON ? BOWLS : anchor.week]
      end
    end
  end
end
