# frozen_string_literal: true

require "rails_helper"

RSpec.describe "MCP timeline tools", type: :request do
  include_context "with MCP"

  let(:universe) { create(:universe, :timeline, owner: user, current_day: "2300-09-25") }
  let(:foreign_universe) { create(:universe, :timeline, owner: stranger) }
  let!(:max) { create(:character, universe:, name: "Max", birth_date: "2275-09-30") }
  let!(:sophie) { create(:character, universe:, name: "Sophie", birth_date: "2275-11-19") }
  let!(:rowan) { create(:character, universe:, name: "Rowan", birth_date: "2264-11-04", death_date: "2300-12-01") }
  let!(:max_quest) do
    create(:event, universe:, name: "Max's quest", start_date: "2294-06-10", end_date: "2298-12-10",
                   characters: [max, rowan])
  end
  let!(:sophie_quest) do
    create(:event, universe:, name: "Sophie's quest", start_date: "2292-09-01", end_date: "2296-07-12",
                   characters: [sophie])
  end
  let!(:meeting) { create(:event, universe:, name: "Meeting", start_date: "2285-10-04", characters: [max, rowan]) }
  let!(:foreign) { create(:character, universe: foreign_universe, name: "Visitor", birth_date: "2270-01-01") }
  let!(:foreign_event) { create(:event, universe: foreign_universe, characters: [foreign]) }

  def read(name, arguments = {}) = tool_data(name, arguments, token: reader)
  def write(name, arguments) = tool_data(name, arguments, token: writer)

  describe "reading" do
    it "gives a character's timeline with ages" do
      expect(read("get_timeline", { character_id: max.id })).to eq(
        "id" => max.id, "name" => "Max", "universe_id" => universe.id, "birth_date" => "2275-09-30",
        "death_date" => nil, "current_day" => "2300-09-25", "age" => 24, "deceased" => false,
        "events" => [
          { "id" => meeting.id, "name" => "Meeting", "start_date" => "2285-10-04", "end_date" => nil, "age" => "10" },
          { "id" => max_quest.id, "name" => "Max's quest", "start_date" => "2294-06-10", "end_date" => "2298-12-10",
            "age" => "18–23" }
        ]
      )
    end

    it "gives a timeline without an age to someone without a birth date" do
      undated = create(:character, universe:, name: "Squire")

      expect(read("get_timeline", { character_id: undated.id }))
        .to include("birth_date" => nil, "age" => nil, "deceased" => nil, "events" => [])
    end

    it "compares characters, with their overlaps and ages" do
      result = read("compare_characters", { character_ids: [max.id, sophie.id] })

      expect(result["characters"].map { |c| [c["name"], c["events"].pluck("name")] })
        .to eq([["Max", ["Meeting", "Max's quest"]], ["Sophie", ["Sophie's quest"]]])
      expect(result["overlaps"]).to eq([
                                         { "events" => [{ "id" => sophie_quest.id, "name" => "Sophie's quest" },
                                                        { "id" => max_quest.id, "name" => "Max's quest" }],
                                           "start_date" => "2294-06-10", "end_date" => "2296-07-12",
                                           "ages" => { "Max" => "18–20", "Sophie" => "18–20" } }
                                       ])
    end

    it "gives the events that compared characters share, within the period" do
      ids = [max.id, rowan.id]
      ages = { "Max" => "10", "Rowan" => "20" }

      expect(read("compare_characters", { character_ids: ids, to: "2290-01-01" })["shared"])
        .to eq([{ "events" => [{ "id" => meeting.id, "name" => "Meeting" }],
                  "start_date" => "2285-10-04", "end_date" => "2285-10-04", "ages" => ages }])
      expect(read("compare_characters", { character_ids: ids })["shared"].size).to eq(2)
    end

    it "compares over a period" do
      result = read("compare_characters", { character_ids: [max.id, sophie.id], from: "2297-01-01", to: "2299-01-01" })

      expect(result["characters"].map { |c| c["events"].pluck("name") }).to eq([["Max's quest"], []])
      expect(result["overlaps"]).to eq([])
    end

    it "lists events by character, name and dates, in order" do
      list = ->(arguments) { read("list_events", { universe_id: universe.id, **arguments })["items"].pluck("name") }

      expect(list.call({})).to eq(["Meeting", "Sophie's quest", "Max's quest"])
      expect(list.call({ character_id: rowan.id })).to eq(["Meeting", "Max's quest"])
      expect(list.call({ name: "QUEST" })).to eq(["Sophie's quest", "Max's quest"])
      expect(list.call({ start_after: "2290-01-01", start_before: "2293-01-01" })).to eq(["Sophie's quest"])
      expect(read("list_events", { universe_id: universe.id, per_page: 1 })).to include("total" => 3, "next_page" => 2)
      expect(read("list_events", { universe_id: universe.id })["items"].first["characters"])
        .to eq([{ "id" => max.id, "name" => "Max", "age" => "10" },
                { "id" => rowan.id, "name" => "Rowan", "age" => "20" }])
    end

    it "gives the text summary" do
      body = call_tool("get_summary", { character_ids: [sophie.id] }, token: reader)
      text = body.dig("result", "content").sole["text"]

      expect(text).to eq(CharacterSummary.new(universe, [sophie.id]).to_text)
      expect(text).to start_with("CHARACTER SUMMARY: Sophie\n")
    end

    it "adds the timeline to get_universe, and dates to get_character" do
      expect(read("get_universe", { id: universe.id })).to include("timeline" => true, "current_day" => "2300-09-25")
      expect(read("get_character", { id: rowan.id }))
        .to include("birth_date" => "2264-11-04", "death_date" => "2300-12-01")
    end
  end

  describe "writing" do
    it "sets and clears a character's dates" do
      expect(write("set_character_dates", { id: sophie.id, birth_date: "2275-11-20", death_date: "2301-01-01" }))
        .to include("birth_date" => "2275-11-20", "death_date" => "2301-01-01")
      write("set_character_dates", { id: sophie.id, birth_date: "2275-11-20", death_date: nil })

      expect(sophie.reload.death_date).to be_nil
    end

    it "refuses a death before the birth" do
      expect(tool_error("set_character_dates", { id: sophie.id, birth_date: "2275-11-19", death_date: "2270-01-01" },
                        token: writer)).to eq("Death date can't be before the birth date")
    end

    it "refuses dates that contradict the character's events" do
      expect(tool_error("set_character_dates", { id: sophie.id, birth_date: nil }, token: writer))
        .to eq("Birth date is needed by events: Sophie's quest")
      expect(sophie.reload.birth_date).to eq("2275-11-19")
    end

    it "creates, changes and deletes an event" do
      created = write("create_event", { universe_id: universe.id, name: "Arena", start_date: "2300-08-20",
                                        end_date: "2300-08-27", character_ids: [sophie.id] })
      event = Event.find(created["id"])
      expect(created).to include("name" => "Arena", "characters" => [{ "id" => sophie.id, "name" => "Sophie",
                                                                       "age" => "24" }])

      write("update_event", { id: event.id, name: "Paraiso Arena", end_date: nil, character_ids: [sophie.id, max.id] })
      expect(event.reload).to have_attributes(name: "Paraiso Arena", end_date: nil)
      expect(event.characters).to contain_exactly(sophie, max)

      expect(tool_data("delete_event", { id: event.id }, token:)).to eq("deleted" => true, "id" => event.id)
      expect(Event.exists?(event.id)).to be(false)
    end

    it "refuses an unborn character, naming them" do
      error = tool_error("create_event", { universe_id: universe.id, name: "Too early", start_date: "2270-01-01",
                                           character_ids: [max.id] }, token: writer)

      expect(error).to eq("Characters must have been born: Max was born 2275-09-30, and the event ends 2270-01-01")
      expect(Event.where(name: "Too early")).to be_empty
    end

    it "leaves the event as it was when a change is refused" do
      tool_error("update_event", { id: meeting.id, character_ids: [sophie.id, max.id], start_date: "2270-01-01" },
                 token: writer)

      expect(meeting.reload).to have_attributes(start_date: "2285-10-04")
      expect(meeting.characters).to contain_exactly(max, rowan)
    end
  end

  describe "limits" do
    it "needs the write scope to write and the delete scope to delete" do
      expect(tool_names(reader)).not_to include("set_character_dates", "create_event", "update_event", "delete_event")
      expect(tool_names(writer)).not_to include("delete_event")
      expect(tool_error("delete_event", { id: meeting.id }, token: writer)).to be_present
      expect(Event.exists?(meeting.id)).to be(true)
    end

    it "treats a stranger's universe and records as absent" do
      user.update!(admin: true)
      calls = [["get_timeline", { character_id: foreign.id }], ["list_events", { universe_id: foreign_universe.id }],
               ["compare_characters", { character_ids: [foreign.id] }],
               ["get_summary", { character_ids: [foreign.id] }],
               ["set_character_dates", { id: foreign.id, birth_date: "2270-01-01" }],
               ["create_event", { universe_id: foreign_universe.id, name: "x", start_date: "2290-01-01" }],
               ["update_event", { id: foreign_event.id, name: "x" }], ["delete_event", { id: foreign_event.id }],
               ["list_events", { universe_id: universe.id, character_id: foreign.id }],
               ["create_event", { universe_id: universe.id, name: "x", start_date: "2290-01-01",
                                  character_ids: [foreign.id] }]]

      calls.each { |name, arguments| expect(tool_error(name, arguments, token:)).to end_with("not found") }
      expect(foreign_event.reload.name).not_to eq("x")
    end

    it "refuses a universe without the timeline" do
      plain = create(:universe, owner: user)
      someone = create(:character, universe: plain)

      [["list_events", { universe_id: plain.id }], ["get_timeline", { character_id: someone.id }],
       ["create_event", { universe_id: plain.id, name: "x", start_date: "2290-01-01" }],
       ["set_character_dates", { id: someone.id, birth_date: "2270-01-01" }]].each do |name, arguments|
        expect(tool_error(name, arguments, token:)).to eq("That universe has no timeline")
      end
    end

    it "refuses characters of different universes together" do
      other = create(:universe, :timeline, owner: user)
      elsewhere = create(:character, universe: other, birth_date: "2270-01-01")

      expect(tool_error("compare_characters", { character_ids: [max.id, elsewhere.id] }, token:))
        .to eq("The characters must be in one universe")
    end
  end
end
