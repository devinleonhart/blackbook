# frozen_string_literal: true

class EventsController < ApplicationController
  before_action :set_event, only: [:edit, :update, :destroy]
  before_action :set_universe, only: [:new, :create]
  before_action :require_timeline

  def new
    @event = @universe.events.build
  end

  def edit; end

  def create
    @event = @universe.events.build(event_params)

    if @event.save
      flash[:success] = "Event created!"
      redirect_to universe_url(@universe)
    else
      refuse(:new)
    end
  end

  def update
    if @event.update(event_params)
      flash[:success] = "Event updated!"
      redirect_to universe_url(@universe)
    else
      refuse(:edit)
    end
  end

  def destroy
    @event.destroy!
    flash[:success] = "Event deleted!"
    redirect_to universe_url(@universe)
  end

  private

  def set_universe
    @universe = Universe.find_by(id: params[:universe_id])
    return unless model_found?(@universe, "Universe", params[:universe_id], universes_url)

    universe_visible_to_user?(@universe)
  end

  def set_event
    @event = Event.find_by(id: params[:id])
    return unless model_found?(@event, "Event", params[:id], universes_url)

    @universe = @event.universe
    universe_visible_to_user?(@universe)
  end

  def require_timeline
    error_and_redirect("This universe has no timeline.", universe_url(@universe)) unless @universe.timeline?
  end

  # The form lists the model's messages.
  def refuse(template)
    render template, status: :unprocessable_content
  end

  # Only the universe's own characters can be chosen; any other id is dropped.
  def event_params
    permitted = params.expect(event: [:name, :start_date, :end_date, { character_ids: [] }])
    if permitted.key?(:character_ids)
      permitted[:character_ids] = @universe.characters.where(id: permitted[:character_ids].compact_blank).ids
    end
    permitted
  end
end
