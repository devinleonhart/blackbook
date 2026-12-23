# frozen_string_literal: true

class TimelineComparisonsController < ApplicationController
  include TimelineUniverse

  before_action :set_universe
  before_action :require_timeline

  # Lanes follow the order the characters were chosen in; ids outside the universe are dropped.
  def show
    ids = Array(params[:character_ids]).compact_blank.map(&:to_i).uniq
    @trimmed = ids.size > TimelineComparison::MAX_CHARACTERS
    ids = ids.first(TimelineComparison::MAX_CHARACTERS)
    found = @universe.characters.where(id: ids).index_by(&:id)
    @crossing = params[:crossing].present?
    @comparison = TimelineComparison.new(universe: @universe, characters: ids.filter_map { |id| found[id] },
                                         only_crossing: @crossing)
    @choices = @universe.characters.where.not(birth_date: nil).order(:name)
  end
end
