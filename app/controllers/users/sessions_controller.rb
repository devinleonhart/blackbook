# frozen_string_literal: true

module Users
  class SessionsController < Devise::SessionsController
    include RateLimited

    limit_attempts :create, to: 10, within: 3.minutes, per_email: 20, email_within: 1.hour
  end
end
