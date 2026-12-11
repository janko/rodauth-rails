require "test_helper"

class CsrfTest < IntegrationTest
  # Rails 8.2 deprecated InvalidAuthenticityToken in favor of InvalidCrossOriginRequest
  CSRF_ERROR = Rails.gem_version >= Gem::Version.new("8.2.0.alpha") ?
    ActionController::InvalidCrossOriginRequest : ActionController::InvalidAuthenticityToken

  # Rails 8.2 doesn't embed authenticity tokens into forms under header-only CSRF verification
  HEADER_ONLY = ActionController::Base.respond_to?(:forgery_protection_verification_strategy) &&
    ApplicationController.forgery_protection_verification_strategy == :header_only

  test "built-in templates include CSRF token" do
    visit "/login"

    if HEADER_ONLY
      assert_no_match %r(name="authenticity_token"), page.html
    else
      assert_match %r(<input type="hidden" name="authenticity_token" value="\S+">), page.html
    end
  end

  if HEADER_ONLY
    test "built-in templates include CSRF token with legacy token verification" do
      ApplicationController.forgery_protection_verification_strategy = :header_or_legacy_token
      visit "/login"

      assert_match %r(<input type="hidden" name="authenticity_token" value="\S+">), page.html
    ensure
      ApplicationController.forgery_protection_verification_strategy = :header_only
    end
  end

  test "custom templates include CSRF token" do
    visit "/reset-password-request"

    if HEADER_ONLY
      assert_no_match %r(name="authenticity_token"), page.html
    else
      assert_match %r(<input type="hidden" name="authenticity_token" value="\S+"( autocomplete="off")? />), page.html
    end
  end

  test "rodauth actions verify CSRF token" do
    assert_raises CSRF_ERROR do
      page.driver.browser.post "/login", {
        "login" => "user@example.com",
        "password" => "secret"
      }, { "HTTP_SEC_FETCH_SITE" => "none" }
    end
  end

  test "rodauth actions reject cross-site requests" do
    assert_raises CSRF_ERROR do
      page.driver.browser.post "/login", {
        "login" => "user@example.com",
        "password" => "secret"
      }, { "HTTP_SEC_FETCH_SITE" => "cross-site" }
    end
  end
end
