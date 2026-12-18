# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Characters", type: :request do
  include_context "with a signed-in owner"

  let(:character) { create(:character, universe: universe, name: "Aria") }

  describe "GET show" do
    it "renders the character for a viewer with access" do
      get character_path(character)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(character.name)
    end

    it "offers universe tags the character does not already have" do
      other = create(:character, universe: universe)
      create(:trait, character: character, name: "hero")
      create(:trait, character: other, name: "villain")

      get character_path(character)

      expect(response.body).to include("villain") # available to add from the universe
    end

    it "redirects with a flash when the character does not exist" do
      get character_path(missing_id)

      expect(response).to redirect_to(universes_url)
      expect(flash[:error]).to be_present
    end

    it "redirects when the universe is not visible to the user" do
      other = create(:character, universe: create(:universe, owner: create(:user)))

      get character_path(other)

      expect(response).to redirect_to(universes_url)
    end
  end

  describe "GET new" do
    it "renders the new-character form" do
      get new_universe_character_path(universe)

      expect(response).to have_http_status(:ok)
    end
  end

  describe "GET edit" do
    it "renders the edit form for an accessible character" do
      get edit_character_path(character)

      expect(response).to have_http_status(:ok)
    end

    it "redirects with a flash when the character does not exist" do
      get edit_character_path(missing_id)

      expect(response).to redirect_to(universes_url)
      expect(flash[:error]).to be_present
    end
  end

  describe "POST create" do
    context "with valid params" do
      it "creates the character and redirects to it" do
        expect do
          post universe_characters_path(universe), params: { character: { name: "New Char" } }
        end.to change(Character, :count).by(1)

        expect(response).to redirect_to(character_url(Character.order(:id).last))
        expect(flash[:success]).to eq("Character created!")
      end
    end

    context "with invalid params" do
      it "does not create and redirects back to new with a flash" do
        expect do
          post universe_characters_path(universe), params: { character: { name: "" } }
        end.not_to change(Character, :count)

        expect(response).to redirect_to(new_universe_character_url(universe))
        expect(flash[:error]).to be_present
      end
    end
  end

  describe "PATCH update" do
    context "with valid params" do
      it "updates and redirects to the character" do
        patch character_path(character), params: { character: { name: "Renamed" } }

        expect(response).to redirect_to(character_url(character))
        expect(character.reload.name).to eq("Renamed")
        expect(flash[:success]).to eq("Character updated!")
      end
    end

    context "with invalid params" do
      it "does not update and redirects back to edit with a flash" do
        patch character_path(character), params: { character: { name: "" } }

        expect(response).to redirect_to(edit_character_url(character))
        expect(character.reload.name).to eq("Aria")
        expect(flash[:error]).to be_present
      end
    end

    it "redirects with a flash when the character does not exist" do
      patch character_path(missing_id), params: { character: { name: "x" } }

      expect(response).to redirect_to(universes_url)
      expect(flash[:error]).to be_present
    end
  end

  describe "DELETE destroy" do
    it "destroys the character and redirects to the universe" do
      character # ensure it exists before the count assertion

      expect do
        delete character_path(character)
      end.to change(Character, :count).by(-1)

      expect(response).to redirect_to(universe_url(universe))
      expect(flash[:success]).to eq("Character deleted!")
    end
  end

  describe "authorization" do
    let(:stranger) { create(:user) }

    before { sign_in(stranger) }

    it "redirects a stranger away from a character they cannot access" do
      get character_path(character)

      expect(response).to redirect_to(universes_url)
    end

    it "prevents a stranger from creating a character in an inaccessible universe" do
      expect do
        post universe_characters_path(universe), params: { character: { name: "Sneaky" } }
      end.not_to change(Character, :count)

      expect(response).to redirect_to(universes_url)
      expect(flash[:error]).to be_present
    end

    it "prevents a stranger from opening the new-character form" do
      get new_universe_character_path(universe)

      expect(response).to redirect_to(universes_url)
    end
  end

  describe "timeline dates" do
    let(:timeline) { create(:universe, owner: owner, timeline: true, current_day: "2300-09-25") }
    let(:knight) { create(:character, universe: timeline, name: "Max") }

    it "shows the date fields on the edit page only when the universe has the timeline" do
      get edit_character_path(knight)
      expect(response.body).to include('name="character[birth_date]"', 'name="character[death_date]"')

      get edit_character_path(character)
      expect(response.body).not_to include("character[birth_date]", "character[death_date]")
    end

    it "saves the dates" do
      patch character_path(knight), params: { character: { birth_date: "2276-01-14", death_date: "" } }

      expect(response).to redirect_to(character_url(knight))
      expect(knight.reload).to have_attributes(birth_date: "2276-01-14", death_date: nil)
    end

    it "refuses a death before the birth and shows why" do
      patch character_path(knight), params: { character: { birth_date: "2276-01-14", death_date: "2270-01-01" } }

      expect(response).to redirect_to(edit_character_url(knight))
      expect(knight.reload.birth_date).to be_nil
      follow_redirect!
      expect(response.body).to include("Death date can&#39;t be before the birth date")
    end

    it "refuses dates for a universe without the timeline" do
      patch character_path(character), params: { character: { birth_date: "2276-01-14" } }

      expect(character.reload.birth_date).to be_nil
      expect(flash[:error]).to include("Birth date needs a universe with the timeline")
    end
  end

  describe "timeline on the character page" do
    let(:timeline) { create(:universe, :timeline, owner:, current_day: "2300-09-25") }
    let(:knight) { create(:character, universe: timeline, name: "Max", birth_date: "2275-09-30") }

    before do
      create(:event, universe: timeline, name: "Quest", start_date: "2294-06-10", end_date: "2298-12-10",
                     characters: [knight])
      create(:event, universe: timeline, name: "Birthday", start_date: "2280-09-30", characters: [knight])
    end

    it "shows the birth, the age on the Current Day, and the events in order with ages" do
      get character_path(knight)

      expect(response.body).to include("2275-09-30", "24 on the Current Day")
      expect(response.body).to match(/Birthday.*?5.*Quest.*?18–23/m)
    end

    it "shows the age at death" do
      knight.update!(death_date: "2299-01-05")

      get character_path(knight)

      expect(response.body).to include("2299-01-05", "23 at death")
      expect(response.body).not_to include("on the Current Day")
    end

    it "offers the text summary to copy" do
      get character_path(knight)

      expect(response.body).to include("CHARACTER SUMMARY: Max", "Copy summary")
    end

    it "shows nothing of the timeline without it" do
      get character_path(character)

      expect(response.body).not_to include("on the Current Day", "Copy summary", 'id="character-timeline"')
    end
  end
end
