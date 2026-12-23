# frozen_string_literal: true

# The rule for being in an event: born by its last day, and not dead before its first. Events check it when
# their dates or characters change, and characters when their own dates do.
Lifespan = Data.define(:birth_date, :death_date) do
  # Why someone could not be there: :undated, :unborn, :dead, or nil. YYYY-MM-DD strings sort in date order.
  def problem_during(first_day, last_day)
    if birth_date.blank? then :undated
    elsif birth_date > last_day then :unborn
    elsif death_date.present? && death_date < first_day then :dead
    end
  end
end
