# frozen_string_literal: true

require "rails_helper"
require "rake"

RSpec.describe "timeline:import", type: :task do
  let(:universe) { create(:universe, name: "Knighthood") }
  let(:file) { file_fixture("chronicler_export.json").to_s }

  before { Rails.application.load_tasks unless Rake::Task.task_defined?("timeline:import") }

  def run(env)
    stub_const("ENV", ENV.to_h.merge(env))
    Rake::Task["timeline:import"].reenable
    Rake::Task["timeline:import"].invoke
  end

  it "prints the unmatched names on a dry run" do
    expect { run("UNIVERSE" => universe.id.to_s, "FILE" => file, "DRY_RUN" => "1") }
      .to output(/Dry run, nothing written.*Unmatched \(4\):\n  Ada Brightwater/m).to_stdout
  end

  it "imports with a mapping file" do
    map = Tempfile.new(["map", ".json"])
    names = ["Ada Brightwater", "Bram “Ironhand” Vale", "Cora Fenn", "Dain Hollow"]
    map.write(names.index_with(nil).to_json)
    map.close

    expect { run("UNIVERSE" => universe.id.to_s, "FILE" => file, "MAP" => map.path) }
      .to output(/Imported into Knighthood.*Events: 3, character links: 4, Current Day: 2300-09-25/m).to_stdout
    expect(universe.characters.count).to eq(4)
  end

  it "aborts with the refusal" do
    expect { run("UNIVERSE" => universe.id.to_s, "FILE" => file) }
      .to raise_error(SystemExit).and output(/Refused, nothing written: No match or mapping for: Ada/).to_stderr
  end
end
