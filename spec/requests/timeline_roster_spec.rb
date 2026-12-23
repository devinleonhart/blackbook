# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Timeline characters page", type: :request do
  include_context "with a signed-in owner"

  let(:universe) { create(:universe, :timeline, owner:, current_day: "2300-09-25") }
  let!(:max) { create(:character, universe:, name: "max", birth_date: "2275-09-30") }
  let!(:squire) { create(:character, universe:, name: "Squire") }

  before do
    create(:character, universe:, name: "Rowan", birth_date: "2264-11-04", death_date: "2299-12-01")
    create_list(:event, 2, universe:, start_date: "2290-01-01", characters: [max])
  end

  def rows
    response.parsed_body.css("[data-character]").map { |row| row.text.squish }
  end

  it "lists the characters by name with their dates, age and events" do
    get universe_character_timelines_path(universe)

    expect(response).to have_http_status(:ok)
    expect(rows).to match([start_with("max"), start_with("Rowan"), start_with("Squire")])
    expect(rows.first).to include("2275-09-30", "24", "2 events")
    expect(rows.second).to include("2264-11-04", "2299-12-01", "35 at death", "0 events")
    expect(rows.third).to include("No birth date")
    expect(response.body).to include(universe_character_timeline_path(universe, squire))
  end

  it "orders by birth, those without one last" do
    get universe_character_timelines_path(universe, sort: "birth")

    expect(rows).to match([start_with("Rowan"), start_with("max"), start_with("Squire")])
  end

  it "counts and shows those without a birth date" do
    get universe_character_timelines_path(universe, missing: 1)

    expect(rows).to match([start_with("Squire")])
    expect(response.body).to include("No birth date (1)")
  end

  it "takes the same number of queries for any number of characters" do
    get universe_character_timelines_path(universe)
    few = count_queries { get universe_character_timelines_path(universe) }
    create_list(:character, 5, universe:, birth_date: "2270-01-01")

    expect(count_queries { get universe_character_timelines_path(universe) }).to eq(few)
  end

  it "leaves out other universes' characters" do
    create(:character, universe: create(:universe, :timeline, owner:), name: "Visitor")

    get universe_character_timelines_path(universe)

    expect(response.body).not_to include("Visitor")
  end

  it "turns a stranger away, and refuses a universe without the timeline" do
    plain = create(:universe, owner:)
    get universe_character_timelines_path(plain)
    expect(response).to redirect_to(universe_url(plain))

    sign_in(create(:user))
    get universe_character_timelines_path(universe)
    expect(response).to redirect_to(universes_url)
  end

  def count_queries(&)
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &)
    count
  end
end
