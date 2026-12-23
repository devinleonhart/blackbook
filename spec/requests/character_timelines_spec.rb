# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Character timeline", type: :request do
  include_context "with a signed-in owner"

  let(:universe) { create(:universe, :timeline, owner:, current_day: "2300-09-25") }
  let(:knight) { create(:character, universe:, name: "Max", birth_date: "2275-09-30") }
  let(:page) { -> { response.parsed_body } }

  before do
    create(:event, universe:, name: "Quest", start_date: "2294-06-10", end_date: "2298-12-10", characters: [knight])
    create(:event, universe:, name: "Birthday", start_date: "2280-09-30", characters: [knight])
  end

  it "shows the birth, the age on the Current Day, and the events in order with ages" do
    get universe_character_timeline_path(universe, knight)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("2275-09-30", "24 on the Current Day")
    expect(response.body).to match(/Birthday.*?5.*Quest.*?18–23/m)
  end

  it "shows the age at death" do
    knight.update!(death_date: "2299-01-05")

    get universe_character_timeline_path(universe, knight)

    expect(response.body).to include("2299-01-05", "23 at death")
    expect(response.body).not_to include("on the Current Day")
  end

  it "offers Compare and the text summary to copy, and links back to the gallery" do
    get universe_character_timeline_path(universe, knight)

    expect(response.body).to include("CHARACTER SUMMARY: Max", "Copy summary",
                                     universe_timeline_compare_path(universe, character_ids: [knight.id]))
    expect(page.call.at_css("main a[href='#{character_path(knight)}']")).to be_present
    expect(page.call.at_css("#bb_universe_tabs a[aria-current='page']").text.squish).to eq("Timeline")
  end

  it "names where it is" do
    get universe_character_timeline_path(universe, knight)

    expect(page.call.at_css("nav[aria-label='Breadcrumb']").text.squish).to eq("#{universe.name} › Timeline › Max")
  end

  it "saves the dates and returns to the timeline" do
    patch universe_character_timeline_path(universe, knight),
          params: { character: { birth_date: "2276-01-14", death_date: "" } }

    expect(response).to redirect_to(universe_character_timeline_url(universe, knight))
    expect(knight.reload).to have_attributes(birth_date: "2276-01-14", death_date: nil)
  end

  it "refuses a death before the birth and shows why on the page" do
    patch universe_character_timeline_path(universe, knight),
          params: { character: { birth_date: "2276-01-14", death_date: "2270-01-01" } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Death date can&#39;t be before the birth date")
    expect(knight.reload.birth_date).to eq("2275-09-30")
  end

  it "refuses to clear the birth of someone with events, and still shows the page" do
    patch universe_character_timeline_path(universe, knight), params: { character: { birth_date: "" } }

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("Birth date is needed by events: Birthday, Quest", "24 on the Current Day")
    expect(knight.reload.birth_date).to eq("2275-09-30")
  end

  it "shows someone without a birth date" do
    undated = create(:character, universe:, name: "Squire")

    get universe_character_timeline_path(universe, undated)

    expect(response.body).to include("No birth date yet")
  end

  it "takes only the dates" do
    patch universe_character_timeline_path(universe, knight),
          params: { character: { birth_date: "2275-09-30", name: "Someone else" } }

    expect(knight.reload.name).to eq("Max")
  end

  it "treats a character of another universe as absent" do
    other = create(:character, universe: create(:universe, :timeline, owner:))

    get universe_character_timeline_path(universe, other)
    expect(response).to redirect_to(universe_events_url(universe))
    patch universe_character_timeline_path(universe, other), params: { character: { birth_date: "2270-01-01" } }
    expect(other.reload.birth_date).to be_nil
  end

  it "turns a stranger away" do
    sign_in(create(:user))

    get universe_character_timeline_path(universe, knight)
    expect(response).to redirect_to(universes_url)
    patch universe_character_timeline_path(universe, knight), params: { character: { birth_date: "2270-01-01" } }
    expect(knight.reload.birth_date).to eq("2275-09-30")
  end

  it "refuses a universe without the timeline" do
    plain = create(:universe, owner:)
    someone = create(:character, universe: plain)

    get universe_character_timeline_path(plain, someone)

    expect(response).to redirect_to(universe_url(plain))
    expect(flash[:error]).to eq("This universe has no timeline.")
  end
end
