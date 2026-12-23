# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Events page", type: :request do
  include_context "with a signed-in owner"

  let(:universe) { create(:universe, :timeline, owner:, current_day: "2299-09-25") }
  let!(:ada) { create(:character, universe:, name: "Ada", birth_date: "2270-05-10") }
  let!(:bram) { create(:character, universe:, name: "Bram", birth_date: "2268-01-01") }
  let!(:cora) { create(:character, universe:, name: "Cora", birth_date: "2271-03-03") }

  let!(:siege) do
    create(:event, universe:, name: "The siege", start_date: "2300-01-01", end_date: "2302-05-10", characters: [ada])
  end
  let!(:early) { create(:event, universe:, name: "Early days", start_date: "2280-01-01", characters: [bram, cora]) }

  before do
    create(:event, universe:, name: "Tie one", start_date: "2290-06-01", characters: [bram])
    create(:event, universe:, name: "Tie two", start_date: "2290-06-01", characters: [cora])
    create(:trait, character: cora, name: "nomad cell")
  end

  def names_in_order
    response.body.scan(/data-event-name="([^"]+)"|data-current-day/).map { |(name)| name || "CURRENT DAY" }
  end

  it "lists events by start date, then by creation, with the Current Day in its place" do
    get universe_events_path(universe)

    expect(response).to have_http_status(:ok)
    expect(names_in_order).to eq(["Early days", "Tie one", "Tie two", "CURRENT DAY", "The siege"])
    expect(response.body).to include("2299-09-25")
  end

  it "puts the Current Day after events that start on it" do
    create(:event, universe:, name: "Today", start_date: "2299-09-25", characters: [ada])

    get universe_events_path(universe)

    expect(names_in_order).to eq(["Early days", "Tie one", "Tie two", "Today", "CURRENT DAY", "The siege"])
  end

  it "shows each character's age, as a range across a birthday" do
    get universe_events_path(universe)

    expect(response.body).to include("Ada", "29–32")
    expect(response.body).to match(/Bram.*?12/m)
  end

  it "filters by character" do
    get universe_events_path(universe, character_id: bram.id)

    expect(names_in_order).to eq(["Early days", "Tie one", "CURRENT DAY"])
  end

  it "filters by trait, keeping the Current Day" do
    get universe_events_path(universe, trait: "nomad cell")

    expect(names_in_order).to eq(["Early days", "Tie two", "CURRENT DAY"])
  end

  it "combines the filters" do
    get universe_events_path(universe, character_id: bram.id, trait: "nomad cell")

    expect(names_in_order).to eq(["Early days", "CURRENT DAY"])
  end

  it "finds events by part of a name, in either case, and says how many" do
    get universe_events_path(universe, q: " TIE ")

    expect(names_in_order).to eq(["Tie one", "Tie two", "CURRENT DAY"])
    expect(response.body).to include("2 events", 'value="TIE"')
  end

  it "combines the name with the other filters" do
    get universe_events_path(universe, q: "tie", character_id: cora.id, trait: "nomad cell")

    expect(names_in_order).to eq(["Tie two", "CURRENT DAY"])
  end

  it "takes the characters % and _ in a name as they are" do
    get universe_events_path(universe, q: "%")

    expect(names_in_order).to eq(["CURRENT DAY"])
    expect(response.body).to include("No events match these filters.")
  end

  it "jumps to each year with events, newest first, and to the Current Day" do
    get universe_events_path(universe)

    links = response.parsed_body.css("nav[aria-label='Jump to a year'] a").pluck("href")
    expect(links).to eq(["#current-day", "#year-2300", "#year-2290", "#year-2280"])
    expect(links.map { |href| response.parsed_body.at_css(href) }).to all(be_present)
  end

  it "leads to the characters and compare pages" do
    get universe_events_path(universe)

    nav = response.parsed_body.css("nav[aria-label='Timeline pages'] a")
    expect(nav.pluck("href")).to eq([universe_events_path(universe), universe_character_timelines_path(universe),
                                     universe_timeline_compare_path(universe)])
    expect(nav.find { |link| link["aria-current"] }.text).to eq("Events")
  end

  it "links each event to its edit page" do
    get universe_events_path(universe)

    expect(response.body).to include(edit_event_path(siege))
  end

  it "is linked from the universe page" do
    get universe_path(universe)

    expect(response.body).to include(universe_events_path(universe))
  end

  it "returns to the events page after an event is saved or deleted" do
    patch event_path(early), params: { event: { name: "Earlier days" } }
    expect(response).to redirect_to(universe_events_url(universe))

    delete event_path(early)
    expect(response).to redirect_to(universe_events_url(universe))
  end

  it "is refused for a universe without the timeline" do
    plain = create(:universe, owner:)

    get universe_events_path(plain)

    expect(response).to redirect_to(universe_url(plain))
    expect(flash[:error]).to eq("This universe has no timeline.")
  end

  it "is refused for a stranger" do
    sign_in(create(:user))

    get universe_events_path(universe)

    expect(response).to redirect_to(universes_url)
    expect(flash[:error]).to include("owner or collaborator")
  end

  it "links each character to the character's timeline" do
    get universe_events_path(universe)

    links = response.parsed_body.css(".bb-timeline-row a").map { |link| [link.text.squish, link["href"]] }
    expect(links).to include(["Ada", universe_character_timeline_path(universe, ada)])
    expect(links.map(&:last)).not_to include(character_path(ada))
  end

  it "names where the event forms are" do
    get new_universe_event_path(universe)
    expect(response.parsed_body.at_css("nav[aria-label='Breadcrumb']").text.squish)
      .to eq("#{universe.name} › Timeline › New event")

    get edit_event_path(siege)
    expect(response.parsed_body.at_css("nav[aria-label='Breadcrumb']").text.squish)
      .to eq("#{universe.name} › Timeline › Edit event")
  end
end
