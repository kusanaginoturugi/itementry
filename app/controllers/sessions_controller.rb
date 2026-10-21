class SessionsController < ApplicationController
  skip_before_action :require_sign_in!

  def new
    redirect_to root_path if signed_in?
  end

  def authentik
    unless AuthentikClient.configured?
      redirect_to new_session_path, alert: "Authentikサインインはまだ準備中です。"
      return
    end

    state = SecureRandom.urlsafe_base64(32)
    session[:authentik_state] = state
    redirect_to AuthentikClient.authorization_url(state: state), allow_other_host: true
  end

  def callback
    unless valid_authentik_state?
      redirect_to new_session_path, alert: "Authentikサインインの確認に失敗しました。もう一度お試しください。"
      return
    end

    if params[:error].present?
      redirect_to new_session_path, alert: "Authentikサインインを完了できませんでした。"
      return
    end

    access_token = AuthentikClient.exchange_code(params[:code].to_s)
    authentik_user = authentik_user_from(AuthentikClient.userinfo(access_token))
    reset_session
    session[:authentik_user] = authentik_user
    redirect_to root_path, notice: "Authentikでサインインしました。"
  rescue AuthentikClient::Error => error
    redirect_to new_session_path, alert: error.message
  end

  def destroy
    reset_session
    redirect_to new_session_path, notice: "サインアウトしました。"
  end

  private

  def valid_authentik_state?
    expected_state = session.delete(:authentik_state).to_s
    returned_state = params[:state].to_s
    expected_state.present? && returned_state.present? &&
      ActiveSupport::SecurityUtils.secure_compare(expected_state, returned_state)
  end

  def authentik_user_from(claims)
    subject = claims["sub"].to_s
    raise AuthentikClient::Error, "Authentikから利用者情報を受け取れませんでした" if subject.blank?

    email = claims["email"].to_s.strip.downcase
    {
      "sub" => subject,
      "email" => email,
      "name" => claims["name"].presence || claims["preferred_username"].presence || email.presence || subject
    }
  end
end
