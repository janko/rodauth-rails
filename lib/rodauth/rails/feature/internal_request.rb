module Rodauth
  module Rails
    module Feature
      module InternalRequest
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

        # Checks whether we're in an internal request and host was not set
        # (Rack 3 returns nil for Rodauth's invalid domain).
        def missing_host?
          super || internal_request? && (request.host.nil? || request.host == INVALID_DOMAIN)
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
