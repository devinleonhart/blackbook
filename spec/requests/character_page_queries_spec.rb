# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Character page queries", type: :request do
  let(:owner) { create(:user) }
  let(:universe) { create(:universe, owner: owner) }
  let(:character) { create(:character, universe: universe) }

  before { sign_in owner }

  # After a first request, so that loading the signed-in user from the session is counted every time.
  # The query cache outlives a request in a spec, and a cached query is not counted.
  def queries_for_page
    get character_path(character)
    ActiveRecord::Base.clear_query_caches_for_current_thread
    count = 0
    counter = lambda do |*, payload|
      count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached]
    end
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get character_path(character) }
    expect(response).to have_http_status(:ok)
    count
  end

  def add_images(number)
    number.times { create(:appearance, character: character, image: create(:image, universe: universe)) }
  end

  it "takes as many queries for six images as for two" do
    add_images(2)
    with_two = queries_for_page

    add_images(4)

    expect(queries_for_page).to eq(with_two)
  end
end
