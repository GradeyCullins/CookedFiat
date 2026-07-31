require "test_helper"

class CanonicalHostRedirectTest < ActionDispatch::IntegrationTest
  def app
    @app ||= CanonicalHostRedirect.new(Rails.application)
  end

  setup do
    https!
    host! CanonicalHostRedirect::REDIRECT_HOST
  end

  test "redirects the www root to the canonical origin" do
    get "/"

    assert_response :moved_permanently
    assert_redirected_to "https://fiat.watch/"
  end

  test "preserves a nested path" do
    get "/costs/milk/2020"

    assert_response :moved_permanently
    assert_redirected_to "https://fiat.watch/costs/milk/2020"
  end

  test "preserves query parameters" do
    get "/costs/milk/2020?foo=bar"

    assert_response :moved_permanently
    assert_redirected_to "https://fiat.watch/costs/milk/2020?foo=bar"
  end

  test "does not redirect the canonical host" do
    host! CanonicalHostRedirect::CANONICAL_HOST

    get "/"

    assert_response :success
  end

  test "does not redirect a container-local health check" do
    host! "cooked_fiat"

    get "/up"

    assert_response :success
  end
end
