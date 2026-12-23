# frozen_string_literal: true

# A character's place on the timeline: dates, age and events. Its dates are edited here, not on the character form.
class CharacterTimelinesController < ApplicationController
  include TimelineUniverse

  before_action :set_universe
  before_action :require_timeline
  before_action :set_character

  def show; end

  def update
    if @edited.update(params.expect(character: [:birth_date, :death_date]))
      flash[:success] = "Dates saved."
      redirect_to universe_character_timeline_url(@universe, @character)
    else
      render :show, status: :unprocessable_content
    end
  end

  private

  def set_character
    @character = @universe.characters.find_by(id: params[:character_id])
    return unless model_found?(@character, "Character", params[:character_id], universe_events_url(@universe))

    # The form's own copy, so that a refused change shows there and the timeline above keeps the saved dates.
    @edited = @universe.characters.find(@character.id)
    @events = @character.events.chronological.to_a
  end
end
