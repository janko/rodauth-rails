module Rodauth
  module Rails
    module Feature
      module InternalRequest
        extend ActiveSupport::Concern

        included do
          auth_private_methods :rails_url_options
        end

        def domain
          return super unless missing_host? && rails_url_options!

          rails_url_options.fetch(:host)
        end

        def base_url
          return super unless missing_host? && domain && rails_url_options!

          scheme = rails_url_options[:protocol] || "http"
          port = rails_url_options[:port]

          url = "#{scheme}://#{domain}"
          url << ":#{port}" if port
          url
        end

        def rails_url_options
          return _rails_url_options if frozen? # handle path_class_methods feature
          @rails_url_options ||= _rails_url_options
        end

        def post_configure
          super

          # Our #domain override (needed when there is no request host) changes
          # the method owner, which hides Rodauth's require_domain warning. So
          # we replicate the warning here, because within a request #domain
          # still falls back to the request host, which can be spoofed.
          if rails_require_domain? && method(:domain).owner == Rodauth::Rails::Feature::InternalRequest
            missing_recommended_configuration("The Rodauth 'domain' configuration method was not used. This can potentially leave the application vulnerable to requests that use malicious or invalid domains.")
          end
        end

        private

        def rails_controller_around
          return yield if internal_request?
          super
        end

        def rails_instrument_request
          return yield if internal_request?
          super
        end

        def rails_instrument_redirection
          return yield if internal_request?
          super
        end

        # Checks whether we're in an internal request and host was not set,
        # or the request doesn't exist such as with path_class_methods feature.
        def missing_host?
          internal_request? && (request.host.nil? || request.host == INVALID_DOMAIN) || scope.nil?
        end

        # The rails feature always loads email_base (and thus require_domain),
        # so we check whether any other enabled feature actually needs it.
        def rails_require_domain?
          (features - [:rails, :email_base]).any? do |name|
            (Rodauth::FEATURES[name].dependencies & [:email_base, :require_domain]).any?
          end
        end

        def rails_url_options!
          rails_url_options.presence or fail Error, "There is no information to set the URL host from. Please set config.action_mailer.default_url_options in your Rails application, configure #domain and #base_url in your Rodauth configuration, or set #rails_url_options on the Rodauth instance."
        end

        def _rails_url_options
          defined?(ActionMailer) ? ActionMailer::Base.default_url_options.dup : {}
        end

        def instance_variables_to_inspect
          variables = instance_variables
          if internal_request? && @internal_request_return_value == self
            variables -= [:@internal_request_block, :@internal_request_return_value, :@internal_request_return_value_set]
          end
          variables
        end
      end
    end
  end
end
