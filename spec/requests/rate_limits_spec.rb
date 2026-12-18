# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Rate limits", type: :request do
  before { RateLimited::STORE.clear }

  let(:user) { create(:user, password: "password123", password_confirmation: "password123") }

  def sign_in_with(email, password, address: "203.0.113.1")
    post user_session_path, params: { user: { email: email, password: password } },
                            headers: { "REMOTE_ADDR" => address }
  end

  describe "sign in" do
    it "refuses an address after ten attempts in three minutes" do
      10.times { |n| sign_in_with("nobody#{n}@example.com", "wrong") }
      sign_in_with(user.email, "password123")

      expect(response).to redirect_to(new_user_session_path)
      expect(flash[:alert]).to eq("Too many attempts. Try again in a few minutes.")
      expect(controller.current_user).to be_nil
    end

    it "lets the address in again after three minutes" do
      10.times { |n| sign_in_with("nobody#{n}@example.com", "wrong") }

      travel 4.minutes do
        sign_in_with(user.email, "password123")
        expect(response).to redirect_to(root_path)
      end
    end

    it "refuses an email after twenty attempts in an hour, from any address" do
      20.times { |n| sign_in_with(user.email, "wrong", address: "203.0.113.#{n + 10}") }
      sign_in_with(user.email.upcase, "password123", address: "198.51.100.1")

      expect(response).to redirect_to(new_user_session_path)
    end

    it "does not count other emails against an email" do
      9.times { |n| sign_in_with("nobody#{n}@example.com", "wrong") }
      sign_in_with(user.email, "password123")

      expect(response).to redirect_to(root_path)
    end
  end

  describe "password reset" do
    def request_reset(email, address: "203.0.113.1")
      post user_password_path, params: { user: { email: email } }, headers: { "REMOTE_ADDR" => address }
    end

    it "sends at most three emails to one address in an hour" do
      expect do
        4.times { |n| request_reset(user.email, address: "203.0.113.#{n + 1}") }
      end.to change(ActionMailer::Base.deliveries, :count).by(3)

      expect(response).to redirect_to(new_user_password_path)
    end

    it "refuses an address after five requests in fifteen minutes" do
      5.times { |n| request_reset("nobody#{n}@example.com") }
      expect { request_reset(user.email) }.not_to change(ActionMailer::Base.deliveries, :count)
    end
  end
end
