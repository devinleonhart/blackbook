# frozen_string_literal: true

class ApplicationController < ActionController::Base
  before_action :authenticate_user!, unless: :devise_controller?
  helper_method :universe_area

  protected

  # The section of a universe a page belongs to, for its tabs: "gallery", "timeline" or "settings".
  # Pages outside a universe have none.
  def universe_area = nil

  def error_and_redirect(message, path)
    flash[:error] = message
    redirect_to path
  end

  def model_found?(model, name, id, path)
    if model.nil?
      error_and_redirect("No #{name} was found with ID: #{id}", path)
      return false
    end
    true
  end

  def universe_visible_to_user?(universe)
    unless universe.visible_to_user?(current_user)
      error_and_redirect(
        "You are not an owner or collaborator of this universe.",
        universes_url
      )
      return false
    end
    true
  end

  def require_admin!
    return if current_user&.admin

    error_and_redirect("You must be an admin to access that page.", universes_url)
  end
end
