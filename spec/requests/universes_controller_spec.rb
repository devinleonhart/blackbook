# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Universes", type: :request do
  include_context "with a signed-in owner"

  describe "GET index" do
    it "lists owned and collaborated universes" do
      owned = create(:universe, owner: owner, name: "Owned U")
      collaborated = create(:universe, owner: create(:user), name: "Collab U")
      create(:collaboration, universe: collaborated, user: owner)

      get universes_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(owned.name, collaborated.name)
    end

    it "shows per-universe character and image counts" do
      create_list(:character, 2, universe: universe)
      create(:image, universe: universe)

      get universes_path

      expect(response.body).to include("2 characters", "1 image")
    end
  end

  describe "GET show" do
    it "renders the universe with its images and tag browser" do
      character = create(:character, universe: universe)
      image = create(:image, universe: universe)
      create(:appearance, image: image, character: character)
      create(:trait, character: character, name: "hero")

      get universe_path(universe)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("hero")
    end

    it "supports the untagged filter" do
      character = create(:character, universe: universe)
      tagged = create(:image, universe: universe)
      create(:appearance, image: tagged, character: character)
      create(:image, universe: universe)

      get universe_path(universe, filter: "untagged")

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Untagged Images")
    end

    it "redirects with a flash when the universe does not exist" do
      get universe_path(missing_id)

      expect(response).to redirect_to(universes_url)
      expect(flash[:error]).to be_present
    end

    it "redirects a user who cannot access the universe" do
      stranger_universe = create(:universe, owner: create(:user))

      get universe_path(stranger_universe)

      expect(response).to redirect_to(universes_url)
    end
  end

  describe "GET new" do
    it "renders the new-universe form for an admin" do
      sign_in(create(:user, admin: true))

      get new_universe_path

      expect(response).to have_http_status(:ok)
    end

    it "forbids a non-admin" do
      get new_universe_path # signed in as a non-admin owner via the shared context

      expect(response).to redirect_to(universes_url)
      expect(flash[:error]).to include("admin")
    end
  end

  describe "GET edit" do
    it "renders the edit form" do
      get edit_universe_path(universe)

      expect(response).to have_http_status(:ok)
    end

    it "redirects with a flash when the universe does not exist" do
      get edit_universe_path(missing_id)

      expect(response).to redirect_to(universes_url)
      expect(flash[:error]).to be_present
    end

    it "redirects a user who cannot access the universe (no collaborator-list leak)" do
      other = create(:universe, owner: create(:user))

      get edit_universe_path(other)

      expect(response).to redirect_to(universes_url)
      expect(flash[:error]).to be_present
    end
  end

  describe "POST create" do
    let(:admin) { create(:user, admin: true) }
    let(:target) { create(:user) }

    before { sign_in(admin) }

    context "with valid params" do
      it "creates the universe for the chosen owner and redirects to user management" do
        expect do
          post universes_path, params: { universe: { name: "New Universe", owner_id: target.id } }
        end.to change { Universe.where(owner: target).count }.by(1)

        expect(response).to redirect_to(users_url)
      end
    end

    context "with invalid params" do
      it "does not create and redirects back to new" do
        expect do
          post universes_path, params: { universe: { name: "", owner_id: target.id } }
        end.not_to change(Universe, :count)

        expect(response).to redirect_to(new_universe_url)
      end
    end

    it "forbids a non-admin from creating a universe" do
      sign_in(create(:user))

      expect do
        post universes_path, params: { universe: { name: "Nope", owner_id: target.id } }
      end.not_to change(Universe, :count)

      expect(response).to redirect_to(universes_url)
      expect(flash[:error]).to include("admin")
    end
  end

  describe "PATCH update" do
    context "with valid params" do
      it "updates the universe for a collaborator" do
        collaborator = create(:user)
        target = create(:universe, owner: create(:user), name: "Old")
        create(:collaboration, universe: target, user: collaborator)

        sign_in(collaborator)
        patch universe_path(target), params: { universe: { name: "Updated" } }

        expect(response).to redirect_to(universes_url)
        expect(target.reload.name).to eq("Updated")
      end
    end

    it "does not let a collaborator take the universe over" do
      collaborator = create(:user)
      target = create(:universe, owner: owner, name: "Old")
      create(:collaboration, universe: target, user: collaborator)

      sign_in(collaborator)
      patch universe_path(target), params: { universe: { name: "Renamed", owner_id: collaborator.id } }

      expect(target.reload).to have_attributes(name: "Renamed", owner: owner)
    end

    it "does not let an owner or an admin change the owner" do
      other = create(:user)

      patch universe_path(universe), params: { universe: { name: "Mine", owner_id: other.id } }
      sign_in(create(:user, admin: true))
      patch universe_path(universe), params: { universe: { name: "Mine", owner_id: other.id } }

      expect(universe.reload.owner).to eq(owner)
    end

    it "does not change the collaborators" do
      collaborator = create(:user)
      outsider = create(:user)
      create(:collaboration, universe: universe, user: collaborator)

      sign_in(collaborator)
      patch universe_path(universe), params: { universe: { name: "Same", collaborator_ids: [outsider.id] } }

      expect(universe.reload.collaborators).to contain_exactly(collaborator)
    end

    context "with invalid params" do
      it "does not update and redirects back to edit with a flash" do
        patch universe_path(universe), params: { universe: { name: "" } }

        expect(response).to redirect_to(edit_universe_url(universe))
        expect(flash[:error]).to be_present
      end
    end
  end

  describe "timeline setting" do
    it "shows the Timeline checkbox and Current Day field on the edit page" do
      get edit_universe_path(universe)

      expect(response.body).to include('name="universe[timeline]"', 'name="universe[current_day]"')
    end

    it "offers the Timeline tab only on a timeline universe" do
      tab = %(href="#{universe_events_path(universe)}")
      get universe_path(universe)
      expect(response.body).not_to include(tab)

      universe.update!(timeline: true, current_day: "2300-09-25")
      get universe_path(universe)
      expect(response.body).to include(tab)
    end

    it "saves the setting and the Current Day" do
      patch universe_path(universe), params: { universe: { timeline: "1", current_day: "2300-09-25" } }

      expect(response).to redirect_to(universes_url)
      expect(universe.reload).to have_attributes(timeline: true, current_day: "2300-09-25")
    end

    it "refuses a Current Day that does not exist and shows why" do
      patch universe_path(universe), params: { universe: { timeline: "1", current_day: "2299-02-29" } }

      expect(response).to redirect_to(edit_universe_url(universe))
      expect(universe.reload.timeline).to be(false)
      follow_redirect!
      expect(response.body).to include("Current day must be a real date written YYYY-MM-DD")
    end
  end
end
