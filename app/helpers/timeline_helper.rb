# frozen_string_literal: true

# Dates on the timeline are YYYY-MM-DD strings; these format them without Date, which is Julian before 1582.
module TimelineHelper
  # The attributes of an event's row. The one just saved, or the one after a deleted one, is scrolled to.
  def event_row_attributes(event)
    { id: "event-#{event.id}", data: ({ controller: "scroll-to" } if flash[:event_id] == event.id) }
  end

  def timeline_year(date)
    date[0, 4].to_i.to_s
  end

  # "14 Jun"
  def timeline_day(date)
    "#{date[8, 2].to_i} #{Date::ABBR_MONTHNAMES[date[5, 2].to_i]}"
  end

  # "→ 19 Jul", or "→ 19 Jul 1349" when the event ends in another year. Nil for a one-day event.
  def timeline_end(event)
    return if event.end_date.nil? || event.end_date == event.start_date

    same_year = event.end_date[0, 4] == event.start_date[0, 4]
    "→ #{timeline_day(event.end_date)}#{" #{timeline_year(event.end_date)}" unless same_year}"
  end

  # "60 days", "8 months", "3 years". Nil for a one-day event.
  def timeline_length(event)
    return if event.end_date.nil? || event.end_date == event.start_date

    days = CalendarDate.days_between(event.start_date, event.end_date) + 1
    if days < 60 then pluralize(days, "day")
    elsif days < 730 then pluralize((days / 30.44).round, "month")
    else pluralize((days / 365.25).round, "year")
    end
  end

  # One colour per compare lane. Neighbours differ in lightness as well as hue, so lanes stay apart without colour.
  LANE_COLORS = %w[#7dd3fc #ea580c #e9d5ff #16a34a #fda4af #ca8a04].freeze

  def lane_color(index)
    LANE_COLORS[index % LANE_COLORS.size]
  end

  # A lane's heading: the first word of the name, or the whole name when another lane shares that word.
  def lane_names(characters)
    firsts = characters.map { |character| character.name.split.first }
    characters.zip(firsts).to_h { |character, first| [character, firsts.count(first) > 1 ? character.name : first] }
  end

  # "4 y 6 m", as on the compare page; "under a month" for less.
  def timeline_span(start_date, end_date)
    months = ((end_date[0, 4].to_i - start_date[0, 4].to_i) * 12) + (end_date[5, 2].to_i - start_date[5, 2].to_i)
    months -= 1 if end_date[8, 2].to_i < start_date[8, 2].to_i
    parts = []
    parts << "#{months / 12} y" if months >= 12
    parts << "#{months % 12} m" if (months % 12).positive?
    parts.empty? ? "under a month" : parts.join(" ")
  end
end
