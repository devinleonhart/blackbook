# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Layout", type: :request do
  include_context "with a signed-in owner"

  let(:universe) { create(:universe, :timeline, owner:, current_day: "2300-09-25") }
  let(:character) { create(:character, universe:, name: "Max") }

  def page = response.parsed_body

  def navbar_text = page.at_css("#bb_navbar").text.squish
  def tabs = page.css("#bb_universe_tabs a").map { |link| link.text.squish }
  def current_tab = page.at_css("#bb_universe_tabs a[aria-current='page']")&.text&.squish

  it "keeps universe and character actions out of the top bar" do
    [universe_path(universe), character_path(character)].each do |path|
      get path
      expect(navbar_text).not_to include("New Character", "Edit Universe", "Edit Character", "Timeline",
                                         "New Event")
      expect(navbar_text).to include("Random", "Slideshow", "Favorites", universe.name)
    end
  end

  it "shows the section tabs inside a universe, marking the current area" do
    { universe_path(universe) => "Gallery", character_path(character) => "Gallery",
      character_traits_path(character) => "Gallery", universe_events_path(universe) => "Timeline",
      universe_timeline_compare_path(universe) => "Timeline", new_universe_event_path(universe) => "Timeline",
      edit_universe_path(universe) => "Settings", new_universe_character_path(universe) => "Gallery" }
      .each do |path, area|
        get path
        expect(tabs).to eq(%w[Gallery Timeline Settings]), path
        expect(current_tab).to eq(area), path
      end
  end

  it "offers the Timeline tab only for a universe with the timeline" do
    get universe_path(create(:universe, owner:))

    expect(tabs).to eq(%w[Gallery Settings])
  end

  it "shows no tabs outside a universe" do
    [universes_path, favorites_path].each do |path|
      get path
      expect(page.at_css("#bb_universe_tabs")).to be_nil, path
    end
  end

  it "puts account links in the account menu, with Admin only for an admin" do
    get universes_path
    menu = page.at_css("#bb_account_menu")
    expect(menu.text).to include(owner.display_name, "Account settings", "Log out")
    expect(menu.text).not_to include("Admin")

    owner.update!(admin: true)
    get universes_path
    expect(page.at_css("#bb_account_menu").text).to include("Admin")
  end

  it "puts each action on its own page" do
    get universe_path(universe)
    expect(page.at_css("a[href='#{new_universe_character_path(universe)}']")&.text&.squish).to eq("New character")

    get character_path(character)
    expect(page.at_css("main a[href='#{edit_character_path(character)}']")&.text&.squish).to eq("Edit")

    get universe_events_path(universe)
    expect(page.at_css("main a[href^='#{new_universe_event_path(universe)}']")&.text&.squish).to eq("New event")
  end
end
