class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  before_action :require_sign_in!

  helper_method :toggle_direction_for, :current_user_name, :signed_in?

  def toggle_direction_for(column)
    current_sort = params[:sort]
    current_direction = params[:direction]
    return "asc" unless current_sort == column
    current_direction == "asc" ? "desc" : "asc"
  end

  private

  def current_user_name
    session.dig(:authentik_user, "name")
  end

  def signed_in?
    session[:authentik_user].present?
  end

  def require_sign_in!
    return unless AuthentikClient.configured?
    return if signed_in?

    redirect_to new_session_path, alert: "サインインが必要です。"
  end
end
