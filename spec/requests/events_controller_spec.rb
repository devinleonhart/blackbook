# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Events", type: :request do
  let(:owner) { create(:user) }
  let(:collaborator) { create(:user) }
  let(:universe) { create(:universe, :timeline, owner:) }
  let!(:max) { create(:character, universe:, name: "Maximilian Lionheart", birth_date: "2276-01-14") }
  let!(:sophie) { create(:character, universe:, name: "Sophie Cruz", birth_date: "2276-03-02") }
  let(:quest) { create(:event, universe:, name: "Max's quest", start_date: "2294-06-10", characters: [max]) }

  let(:valid_params) do
    { event: { name: "Sophie's quest", start_date: "2294-02-01", end_date: "2296-07-12",
               character_ids: ["", sophie.id.to_s] } }
  end

  before { create(:collaboration, universe:, user: collaborator) }

  [:owner, :collaborator].each do |role|
    context "when signed in as the #{role}" do
      before { sign_in(public_send(role)) }

      it "shows the new event form with the universe's characters" do
        get new_universe_event_path(universe)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("Maximilian Lionheart", "Sophie Cruz", 'name="event[start_date]"')
      end

      it "creates an event with its characters" do
        expect { post universe_events_path(universe), params: valid_params }.to change(Event, :count).by(1)

        event = Event.last
        expect(event).to have_attributes(name: "Sophie's quest", start_date: "2294-02-01", end_date: "2296-07-12")
        expect(event.characters).to contain_exactly(sophie)
        expect(response).to redirect_to(universe_events_url(universe))
        expect(flash[:success]).to eq("Event created!")
      end

      it "shows the edit form with the event's characters chosen" do
        get edit_event_path(quest)

        expect(response).to have_http_status(:ok)
        chosen = %(data-character-id="#{max.id}" data-name="Maximilian Lionheart" data-selected="true")
        expect(response.body).to include("Max&#39;s quest", chosen)
      end

      it "updates an event and its characters" do
        patch event_path(quest), params: { event: { name: "Both quests", character_ids: ["", max.id, sophie.id] } }

        expect(quest.reload.name).to eq("Both quests")
        expect(quest.characters).to contain_exactly(max, sophie)
        expect(flash[:success]).to eq("Event updated!")
      end

      it "removes every character when none is chosen" do
        patch event_path(quest), params: { event: { character_ids: [""] } }

        expect(quest.reload.characters).to be_empty
      end

      it "deletes an event" do
        quest
        expect { delete event_path(quest) }.to change(Event, :count).by(-1)

        expect(response).to redirect_to(universe_events_url(universe))
        expect(max.reload).to be_persisted
      end
    end
  end

  context "when refused by the model" do
    before { sign_in(owner) }

    it "shows the alive rule's message and keeps what was entered" do
      params = valid_params.deep_merge(event: { start_date: "2270-01-01", end_date: "2270-12-31" })

      expect { post universe_events_path(universe), params: }.not_to change(Event, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Sophie Cruz was born 2276-03-02, and the event ends 2270-12-31",
                                       'value="Sophie&#39;s quest"')
    end

    it "shows the message on edit and leaves the event unchanged" do
      patch event_path(quest), params: { event: { start_date: "2294-06-10", end_date: "2294-06-01" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("End date can&#39;t be before the start date")
      expect(quest.reload.end_date).to be_nil
    end

    it "ignores a character of another universe" do
      visitor = create(:character, universe: create(:universe, :timeline), birth_date: "2270-01-01")

      post universe_events_path(universe), params: valid_params.deep_merge(event: { character_ids: [visitor.id] })

      expect(Event.last.characters).to be_empty
    end
  end

  context "when the universe has no timeline" do
    before { sign_in(owner) }

    it "refuses the event pages" do
      plain = create(:universe, owner:)

      get new_universe_event_path(plain)

      expect(response).to redirect_to(universe_url(plain))
      expect(flash[:error]).to eq("This universe has no timeline.")
    end
  end

  context "when signed in as a stranger" do
    before { sign_in(create(:user)) }

    it "refuses every action as for characters" do
      quest
      requests = [
        -> { get new_universe_event_path(universe) },
        -> { post universe_events_path(universe), params: valid_params },
        -> { get edit_event_path(quest) },
        -> { patch event_path(quest), params: { event: { name: "Taken" } } },
        -> { delete event_path(quest) }
      ]

      requests.each do |request|
        request.call
        expect(response).to redirect_to(universes_url)
        expect(flash[:error]).to include("owner or collaborator")
      end
      expect(quest.reload.name).to eq("Max's quest")
      expect(Event.count).to eq(1)
    end

    it "refuses an event that does not exist" do
      get edit_event_path(0)

      expect(response).to redirect_to(universes_url)
      expect(flash[:error]).to eq("No Event was found with ID: 0")
    end
  end
end
