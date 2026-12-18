# frozen_string_literal: true

module BlackbookMcp
  # The records that a user owns or collaborates on. Being an admin gives nothing here.
  class Access
    attr_reader :user

    def initialize(user)
      @user = user
    end

    def universes
      Universe.where(id: Universe.accessible_to(user).reselect(:id))
    end

    def characters
      Character.where(universe_id: universes.select(:id))
    end

    def images
      Image.where(universe_id: universes.select(:id))
    end

    def traits
      Trait.where(character_id: characters.select(:id))
    end

    def events
      Event.where(universe_id: universes.select(:id))
    end

    def universe(id) = find(universes, id)
    def character(id) = find(characters, id)
    def image(id) = find(images, id)
    def trait(id) = find(traits, id)
    def event(id) = find(events, id)

    def timeline_universe(id) = timeline(universe(id))

    # A character whose universe keeps a timeline.
    def dated_character(id)
      character(id).tap { |found| timeline(found.universe) }
    end

    # Characters of one timeline universe, in the order given.
    def dated_characters(ids)
      found = characters.where(id: ids).index_by(&:id)
      raise Refused, "Character not found" unless ids.all? { |id| found.key?(id) }

      list = ids.uniq.map { |id| found[id] }
      raise Refused, "The characters must be in one universe" if list.map(&:universe_id).uniq.size > 1

      timeline(list.first.universe)
      list
    end

    def owned_universe(id)
      universe(id).tap do |found|
        raise Refused, "Only the universe's owner may manage its collaborators" unless found.owner_id == user.id
      end
    end

    private

    def timeline(universe)
      raise Refused, "That universe has no timeline" unless universe.timeline?

      universe
    end

    def find(scope, id)
      scope.find_by(id: id) || raise(Refused, "#{scope.model_name.human} not found")
    end
  end
end
