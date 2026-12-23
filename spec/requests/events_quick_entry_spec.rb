# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Entering events quickly", type: :request do
  include_context "with a signed-in owner"

  let(:universe) { create(:universe, :timeline, owner:) }
  let!(:max) { create(:character, universe:, name: "Max", birth_date: "2275-09-30") }
  let!(:quest) do
    create(:event, universe:, name: "Quest", start_date: "2294-06-10", end_date: "2298-12-10", characters: [max])
  end
  let(:timeline) { universe_character_timeline_path(universe, max) }

  def chosen
    response.parsed_body.css("[data-selected='true']").pluck("data-name")
  end

  def offered
    response.parsed_body.css("[data-appearance-picker-target='option']").pluck("data-name")
  end

  it "adds an event from a character's timeline with them chosen, and returns there" do
    get timeline
    link = response.parsed_body.css("#character-timeline a").find { |a| a.text == "Add event" }
    get link["href"]
    expect(chosen).to eq(["Max"])
    expect(response.parsed_body.at_css("input[name='return_to']")["value"]).to eq(timeline)

    post universe_events_path(universe),
         params: { return_to: timeline, event: { name: "Feast", start_date: "2299-01-01" } }
    expect(response).to redirect_to(timeline)
  end

  it "does not choose another universe's character, or one without a birth date" do
    visitor = create(:character, universe: create(:universe, :timeline, owner:), birth_date: "2270-01-01")
    squire = create(:character, universe:, name: "Squire")

    get new_universe_event_path(universe, character_ids: [visitor.id, squire.id, max.id])

    expect(chosen).to eq(["Max"])
  end

  it "duplicates an event into the new form without saving" do
    get edit_event_path(quest)
    link = response.parsed_body.css("main a").find { |a| a.text == "Duplicate" }

    expect { get link["href"] }.not_to change(Event, :count)
    expect(response.body).to include('value="Quest"', 'value="2294-06-10"', 'value="2298-12-10"')
    expect(chosen).to eq(["Max"])
  end

  it "does not duplicate another universe's event" do
    foreign = create(:event, name: "Secret")

    get new_universe_event_path(universe, from: foreign.id)

    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include("Secret")
  end

  it "returns to the filtered page after a save or a deletion, and marks the event" do
    back = universe_events_path(universe, q: "que")

    patch event_path(quest), params: { return_to: back, event: { name: "The quest" } }
    expect(response).to redirect_to(back)
    follow_redirect!
    expect(response.parsed_body.at_css("[data-controller='scroll-to']")["id"]).to eq("event-#{quest.id}")

    delete event_path(quest), params: { return_to: back }
    expect(response).to redirect_to(back)
  end

  it "keeps the way back when the event is refused" do
    patch event_path(quest), params: { return_to: timeline, event: { name: "" } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.parsed_body.at_css("input[name='return_to']")["value"]).to eq(timeline)
    expect(response.parsed_body.css("form a").find { |a| a.text == "Cancel" }["href"]).to start_with(timeline)
  end

  it "ignores an address outside the site" do
    ["https://evil.example/", "//evil.example", "javascript:alert(1)"].each do |address|
      get edit_event_path(quest, return_to: address)
      expect(response.body).not_to include("evil.example", "javascript:")

      patch event_path(quest), params: { return_to: address, event: { name: "Quest" } }
      expect(response).to redirect_to(universe_events_url(universe))
    end
  end

  it "offers only characters with a birth date, and says where to find the rest" do
    create(:character, universe:, name: "Squire")

    get new_universe_event_path(universe)

    expect(offered).to eq(["Max"])
    expect(response.body).to include(universe_character_timelines_path(universe, missing: 1))
  end

  it "keeps offering someone already chosen whose birth date is gone" do
    max.update_columns(birth_date: nil) # rubocop:disable Rails/SkipsModelValidations

    get edit_event_path(quest)

    expect(chosen).to eq(["Max"])
  end
end
