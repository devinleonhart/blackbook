# frozen_string_literal: true

namespace :timeline do
  desc "Load a Chronicler export into a universe: UNIVERSE=<id> FILE=<export.json> [MAP=<map.json>] [DRY_RUN=1]"
  task import: :environment do
    universe = Universe.find(ENV.fetch("UNIVERSE"))
    export = JSON.parse(File.read(ENV.fetch("FILE")))
    mapping = ENV["MAP"].present? ? JSON.parse(File.read(ENV["MAP"])) : {}
    dry_run = ENV["DRY_RUN"].present?

    result = ChroniclerImport.new(universe:, export:, mapping:, dry_run:).call

    puts "#{dry_run ? 'Dry run, nothing written' : 'Imported'} into #{universe.name} (#{universe.id})"
    puts "Matched: #{result.matched}"
    puts "To create (#{result.created.size}): #{result.created.join(', ')}"
    puts "Events: #{result.events}, character links: #{result.links}, Current Day: #{result.current_day}"
    puts "New traits: #{result.traits}" unless dry_run
    puts("Unmatched (#{result.unmatched.size}):", result.unmatched.map { |name| "  #{name}" }) if result.unmatched.any?
  rescue ChroniclerImport::Refused => error
    abort "Refused, nothing written: #{error.message}"
  end
end
