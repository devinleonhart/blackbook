# frozen_string_literal: true

module BlackbookMcp
  module UniverseTools
    extend ToolSet

    def self.present(universe, access)
      Present.universes([universe], access.user).first
    end

    def self.collaborator(email)
      User.find_by(email: email.to_s.strip.downcase) || raise(Refused, "No user has that email")
    end

    tool("list_universes", :read, "List the universes you own or collaborate on, with counts") do |_, access|
      Present.universes(access.universes.includes(:owner).order(:id).to_a, access.user)
    end

    tool("get_universe", :read, "Get a universe with its counts and its traits", { id: id }) do |input, access|
      universe = access.universe(input[:id])
      present(universe, access).merge(
        untagged_images: universe.images.untagged.count, traits: Present.trait_counts(universe),
        timeline: universe.timeline, current_day: universe.current_day
      )
    end

    tool("list_traits", :read, "List a universe's traits, with how many characters have each",
         { universe_id: id }) do |input, access|
      Present.trait_counts(access.universe(input[:universe_id]))
    end

    # As on the site, only an admin creates a universe; here its owner is always the admin.
    tool("create_universe", :write, "Create a universe that you own. Only an admin may",
         { name: text }) do |input, access|
      raise Refused, "Only an admin may create a universe" unless access.user.admin

      present(access.user.owned_universes.create!(name: input[:name]), access)
    end

    tool("update_universe", :write, "Rename a universe", { id: id, name: text }) do |input, access|
      present(access.universe(input[:id]).tap { |universe| universe.update!(name: input[:name]) }, access)
    end

    tool("list_collaborators", :read, "List a universe's collaborators",
         { universe_id: id }) do |input, access|
      Present.collaborators(access.universe(input[:universe_id]))
    end

    tool("add_collaborator", :write, "Let the user with an email collaborate on a universe you own",
         { universe_id: id, email: text }) do |input, access|
      universe = access.owned_universe(input[:universe_id])
      universe.collaborations.create!(user: collaborator(input[:email]))
      Present.collaborators(universe)
    end

    tool("remove_collaborator", :delete, "Stop the user with an email collaborating on a universe you own",
         { universe_id: id, email: text }) do |input, access|
      universe = access.owned_universe(input[:universe_id])
      collaboration = universe.collaborations.find_by(user: collaborator(input[:email]))
      raise Refused, "That user does not collaborate on the universe" if collaboration.nil?

      collaboration.destroy!
      Present.collaborators(universe)
    end
  end
end
