# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Timeline compare page", type: :request do
  let(:owner) { create(:user) }
  let(:universe) { create(:universe, :timeline, owner:) }
  let!(:max) { create(:character, universe:, name: "Maximilian Lionheart", birth_date: "2275-09-30") }
  let!(:sophie) { create(:character, universe:, name: "Sophie Cruz", birth_date: "2275-11-19") }

  before do
    create(:event, universe:, name: "Max's quest", start_date: "2294-06-10", end_date: "2298-12-10", characters: [max])
    create(:event, universe:, name: "Sophie's quest", start_date: "2292-09-01", end_date: "2296-07-12",
                   characters: [sophie])
  end

  def compare_path(**params)
    universe_timeline_compare_path(universe, **params)
  end

  it "shows the chosen characters' lanes, events and overlap to the owner" do
    sign_in(owner)

    get compare_path(character_ids: [max.id, sophie.id])

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Max&#39;s quest", "Sophie&#39;s quest", "2294-06-10", "2296-07-12", "18–20")
    expect(response.body.scan("data-lane=").size).to eq(2)
  end

  it "shows it to a collaborator" do
    collaborator = create(:user)
    create(:collaboration, universe:, user: collaborator)
    sign_in(collaborator)

    get compare_path(character_ids: [max.id])

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Max&#39;s quest")
  end

  it "asks for characters when none are chosen" do
    sign_in(owner)

    get compare_path

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Choose characters to compare")
  end

  it "keeps only crossing events when asked" do
    create(:event, universe:, name: "Max alone", start_date: "2299-01-01", characters: [max])
    sign_in(owner)

    get compare_path(character_ids: [max.id, sophie.id], crossing: 1)

    rows = response.body.scan(%r{<span class="bb-cmp-name[^"]*">([^<]+)</span>}).flatten
    expect(rows).to include("Max&#39;s quest")
    expect(rows).not_to include("Max alone")
  end

  it "ignores characters of another universe" do
    visitor = create(:character, universe: create(:universe, :timeline), name: "Visitor", birth_date: "2270-01-01")
    sign_in(owner)

    get compare_path(character_ids: [max.id, visitor.id])

    expect(response.body).not_to include("Visitor")
    expect(response.body.scan("data-lane=").size).to eq(1)
  end

  it "is linked from the events page and the character's timeline" do
    sign_in(owner)

    get universe_events_path(universe)
    expect(response.body).to include(compare_path)

    get universe_character_timeline_path(universe, max)
    expect(response.body).to include(CGI.escapeHTML(compare_path(character_ids: [max.id])))
  end

  it "is refused for a stranger" do
    sign_in(create(:user))

    get compare_path(character_ids: [max.id])

    expect(response).to redirect_to(universes_url)
    expect(flash[:error]).to include("owner or collaborator")
  end

  it "is refused for a universe without the timeline" do
    plain = create(:universe, owner:)
    sign_in(owner)

    get universe_timeline_compare_path(plain)

    expect(response).to redirect_to(universe_url(plain))
    expect(flash[:error]).to eq("This universe has no timeline.")
  end

  it "offers the text summary of the chosen characters" do
    sign_in(owner)

    get compare_path(character_ids: [max.id, sophie.id])

    expect(response.body).to include("SUMMARY: Maximilian Lionheart, Sophie Cruz", "Copy summary")
  end

  it "links the chosen characters to their timelines" do
    sign_in(owner)

    get compare_path(character_ids: [max.id, sophie.id])

    hrefs = response.parsed_body.css("main a").pluck("href")
    expect(hrefs).to include(universe_character_timeline_path(universe, max),
                             universe_character_timeline_path(universe, sophie))
    expect(hrefs).not_to include(character_path(max))
  end

  it "groups the events they share apart from the overlaps" do
    create(:event, universe:, name: "Arena", start_date: "2299-03-03", characters: [max, sophie])
    sign_in(owner)

    get compare_path(character_ids: [max.id, sophie.id])

    shared = response.parsed_body.at_css("[data-shared-events]").text.squish
    expect(shared).to include("Arena", "2299-03-03", "Maximilian 23", "Sophie 23")
    expect(shared).not_to include("quest")
  end

  it "says when there is nothing shared or overlapping" do
    sign_in(owner)

    get compare_path(character_ids: [max.id])

    expect(response.body).to include("Choose at least two characters")
  end

  it "compares at most 50 characters, and says so" do
    ids = create_list(:character, 51, universe:, birth_date: "2270-01-01").map(&:id)
    sign_in(owner)

    get compare_path(character_ids: ids)

    expect(response.body.scan("data-lane=").size).to eq(50)
    expect(response.body).to include("Only the first 50 characters are shown.")
  end

  it "offers all events or only the overlaps, without helper text" do
    sign_in(owner)

    get compare_path(character_ids: [max.id, sophie.id])

    expect(response.body).to include("All events", "Overlaps only")
    expect(response.body).not_to include("Only where they cross", "Pick any characters")
  end
end
