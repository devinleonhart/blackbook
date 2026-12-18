# frozen_string_literal: true

# For controllers of timeline pages: finds the universe the user may see, and turns away one without a timeline.
module TimelineUniverse
  private

  def universe_area = "timeline"

  def set_universe
    @universe = Universe.find_by(id: params[:universe_id])
    return unless model_found?(@universe, "Universe", params[:universe_id], universes_url)

    universe_visible_to_user?(@universe)
  end

  def require_timeline
    error_and_redirect("This universe has no timeline.", universe_url(@universe)) unless @universe.timeline?
  end
end
