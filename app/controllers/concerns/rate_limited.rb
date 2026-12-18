# frozen_string_literal: true

# Limits on the forms that guess or send passwords. Counts are kept in the process: Puma runs one, so every
# thread shares them. They are reset when the application restarts.
module RateLimited
  extend ActiveSupport::Concern

  STORE = ActiveSupport::Cache::MemoryStore.new

  class_methods do
    # At most `to` posts to the action in `within`, from one address and for one email. Prepended, because Devise
    # signs a user in from the form in a callback of its own.
    def limit_attempts(action, to:, within:, per_email:, email_within:)
      rate_limit to: to, within: within, only: action, store: STORE, name: "address", prepend: true,
                 with: -> { refuse_attempt }
      rate_limit to: per_email, within: email_within, only: action, store: STORE, name: "email", prepend: true,
                 by: -> { attempted_email }, with: -> { refuse_attempt }
    end
  end

  private

  def attempted_email
    params.dig(resource_name, :email).to_s.strip.downcase
  end

  def refuse_attempt
    flash[:alert] = "Too many attempts. Try again in a few minutes."
    redirect_to({ action: :new }, status: :see_other)
  end
end
