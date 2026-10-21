require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  test "pages stay open while authentik is not configured" do
    get receipts_url

    assert_response :success
  end

  test "requires sign in when authentik is configured" do
    with_authentik_env do
      get receipts_url

      assert_redirected_to new_session_path
    end
  end

  test "health check stays open when authentik is configured" do
    with_authentik_env do
      get rails_health_check_url

      assert_response :success
    end
  end

  test "redirects to authentik with state" do
    with_authentik_env do
      get authentik_login_path

      assert_response :redirect
      assert_match %r{\Ahttps://auth\.showway\.biz/application/o/authorize/\?}, response.location
      assert_includes response.location, "client_id=test-client"
      assert_includes response.location, "redirect_uri=https%3A%2F%2Fitementry.showway.biz%2Fauth%2Fcallback"
    end
  end

  test "callback signs in and sign out ends the session" do
    with_authentik_env do
      sign_in_with_authentik({ "sub" => "ak-1", "email" => "staff@example.com", "name" => "担当者" })

      assert_redirected_to root_path
      get receipts_url
      assert_response :success
      assert_includes response.body, "担当者"

      delete session_path
      assert_redirected_to new_session_path
      get receipts_url
      assert_redirected_to new_session_path
    end
  end

  test "callback rejects mismatched state" do
    with_authentik_env do
      get authentik_login_path
      get authentik_callback_path, params: { state: "wrong", code: "code" }

      assert_redirected_to new_session_path
      get receipts_url
      assert_redirected_to new_session_path
    end
  end

  private

  def with_authentik_env
    original = ENV.to_h.slice("AUTHENTIK_CLIENT_ID", "AUTHENTIK_CLIENT_SECRET")
    ENV["AUTHENTIK_CLIENT_ID"] = "test-client"
    ENV["AUTHENTIK_CLIENT_SECRET"] = "test-secret"
    yield
  ensure
    %w[AUTHENTIK_CLIENT_ID AUTHENTIK_CLIENT_SECRET].each { |key| ENV[key] = original[key] }
  end

  def sign_in_with_authentik(claims)
    singleton = AuthentikClient.singleton_class
    originals = { exchange_code: AuthentikClient.method(:exchange_code), userinfo: AuthentikClient.method(:userinfo) }
    singleton.define_method(:exchange_code) { |_code| "access-token" }
    singleton.define_method(:userinfo) { |_token| claims }

    get authentik_login_path
    state = Rack::Utils.parse_query(URI(response.location).query).fetch("state")
    get authentik_callback_path, params: { state: state, code: "code" }
  ensure
    originals.each { |name, method| singleton.define_method(name, method) }
  end
end
