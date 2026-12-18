# frozen_string_literal: true

module Users
  # Each reset request sends an email.
  class PasswordsController < Devise::PasswordsController
    include RateLimited

    limit_attempts :create, to: 5, within: 15.minutes, per_email: 3, email_within: 1.hour
  end
end
