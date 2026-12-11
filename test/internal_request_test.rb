require "test_helper"

class InternalRequestTest < UnitTest
  test "inheriting URL options from Action Mailer" do
    RodauthApp.rodauth.create_account(login: "user@example.com", password: "secret")
    email = ActionMailer::Base.deliveries.last
    assert_match %r{https://example\.com}, email.body.to_s
  end

  test "overriding URL options directly" do
    rodauth = RodauthApp.rodauth.allocate
    rodauth.rails_url_options[:host] = "sub.example.com"

    assert_equal "https://sub.example.com", rodauth.base_url
    assert_equal "example.com", ActionMailer::Base.default_url_options[:host]
  end

  test "overriding URL options via rack env" do
    env = { "HTTP_HOST" => "foobar.com", "rack.url_scheme" => "http" }
    RodauthApp.rodauth.create_account(login: "user@example.com", password: "secret", env: env)
    email = ActionMailer::Base.deliveries.last
    assert_match %r{http://foobar\.com}, email.body.to_s
  end

  test "warns when domain is not configured" do
    _, stderr = capture_io { Rodauth::Rails.lib(render: false) { enable :reset_password } }
    assert_match "The Rodauth 'domain' configuration method was not used", stderr

    _, stderr = capture_io { Rodauth::Rails.lib(render: false) { enable :reset_password; domain "example.com" } }
    refute_match "'domain' configuration method", stderr

    _, stderr = capture_io { Rodauth::Rails.lib(render: false) { enable :login; already_logged_in { redirect "/" } } }
    refute_match "'domain' configuration method", stderr
  end

  test "missing Action Mailer default URL options" do
    ActionMailer::Base.default_url_options = {}
    assert_equal "/create-account", RodauthApp.rodauth.create_account_path
    assert_raises Rodauth::Rails::Error do
      RodauthApp.rodauth.create_account_url
    end
    assert_raises Rodauth::Rails::Error do
      RodauthApp.rodauth.create_account(login: "user@example.com", password: "secret")
    end
  ensure
    ActionMailer::Base.default_url_options = { host: "example.com", protocol: "https" }
  end

  test "building base URL from Action Mailer default URL options" do
    ActionMailer::Base.default_url_options = { host: "example.com", protocol: "https", port: 443, script_name: "/app" }
    assert_equal "https://example.com/create-account", RodauthApp.rodauth.create_account_url

    ActionMailer::Base.default_url_options = { host: "example.com", protocol: "https://", port: 3000 }
    assert_equal "https://example.com:3000/create-account", RodauthApp.rodauth.create_account_url

    ActionMailer::Base.default_url_options = { host: "example.com" }
    assert_equal "http://example.com/create-account", RodauthApp.rodauth.create_account_url
  ensure
    ActionMailer::Base.default_url_options = { host: "example.com", protocol: "https" }
  end

  test "internal request eval" do
    path = RodauthApp.rodauth.internal_request_eval { login_path }
    assert_equal "/login", path
  end

  test "skipping callbacks" do
    env = { "QUERY_STRING" => "early_return=true" }
    RodauthApp.rodauth.create_account(login: "user@example.com", password: "secret", env: env)
    assert_equal 1, Account.count
  end

  test "skipping rescue handlers" do
    params = { "raise" => "true" }
    assert_raises NotImplementedError do
      RodauthApp.rodauth.create_account(login: "user@example.com", password: "secret", params: params)
    end
  end

  test "skipping instrumentation" do
    events = []
    ActiveSupport::Notifications.subscribe(/action_controller/) { |event| events << event }
    RodauthApp.rodauth.create_account(login: "user@example.com", password: "secret")
    assert_empty events
  end

  test "path class methods" do
    assert_equal "https://example.com/create-account", RodauthApp.rodauth.create_account_url
  end

  test "inspect output" do
    rodauth = Rodauth::Rails.rodauth
    refute_includes rodauth.inspect, "@internal_request_block"
    refute_includes rodauth.inspect, "@internal_request_return_value"
  end if RUBY_VERSION >= "4.0"
end
