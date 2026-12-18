# frozen_string_literal: true

class FavoritesController < ApplicationController
  PER_PAGE = 40

  # A page of the user's favorites, ordered by universe so that each universe's share of the page stays together.
  def index
    favorites = Image.joins(:image_favorites).where(image_favorites: { user_id: current_user.id })

    @page = favorites
            .joins(:universe)
            .includes(:universe)
            .with_attached_image_file
            .order(Arel.sql("LOWER(universes.name)"), created_at: :desc, id: :desc)
            .paginate(page: params[:page], per_page: PER_PAGE)
    @favorites_by_universe = @page.group_by(&:universe)
    @universes = @favorites_by_universe.keys
    @favorite_counts = favorites.group(:universe_id).count
  end
end
