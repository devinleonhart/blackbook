# frozen_string_literal: true

class EventsController < ApplicationController
  include TimelineUniverse

  before_action :set_event, only: [:edit, :update, :destroy]
  before_action :set_universe, only: [:index, :new, :create]
  before_action :require_timeline
  helper_method :return_path

  def index
    @filter_character = @universe.characters.find_by(id: params[:character_id]) if params[:character_id].present?
    @trait_name = params[:trait].to_s.strip.downcase.presence
    @query = params[:q].to_s.strip.presence

    @events = @universe.events.chronological.includes(:characters)
    @events = @events.with_character(@filter_character) if @filter_character
    @events = @events.with_trait(@trait_name) if @trait_name
    @events = @events.named(@query) if @query

    @character_options = @universe.characters.where(id: EventCharacter.select(:character_id)).order(:name)
    @trait_options = Trait.joins(:character).where(characters: { universe_id: @universe.id })
                          .distinct.order(:name).pluck(:name)
  end

  # Blank, with characters already chosen, or filled from another event.
  def new
    source = @universe.events.find_by(id: params[:from]) if params[:from].present?
    @event = @universe.events.build(source&.slice(:name, :start_date, :end_date))
    @event.characters = source ? source.characters : @universe.characters.dated.where(id: params[:character_ids])
  end

  def edit; end

  def create
    @event = @universe.events.build(event_params)

    if @event.save
      finish("Event created!", @event)
    else
      refuse(:new)
    end
  end

  def update
    if @event.update(event_params)
      finish("Event updated!", @event)
    else
      refuse(:edit)
    end
  end

  def destroy
    @event.destroy!
    finish("Event deleted!", @universe.events.chronological.find_by(start_date: @event.start_date..))
  end

  private

  # The page the event was opened from, if it is on this site; otherwise the events page.
  def return_path
    url_from(params[:return_to].to_s) || universe_events_url(@universe)
  end

  # Goes back, and brings an event into view there.
  def finish(message, event)
    flash[:success] = message
    flash[:event_id] = event&.id
    redirect_to return_path
  end

  def set_event
    @event = Event.find_by(id: params[:id])
    return unless model_found?(@event, "Event", params[:id], universes_url)

    @universe = @event.universe
    universe_visible_to_user?(@universe)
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
