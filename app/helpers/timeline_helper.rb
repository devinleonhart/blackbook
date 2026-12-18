# frozen_string_literal: true

# Dates on the timeline are YYYY-MM-DD strings; these format them without Date, which is Julian before 1582.
module TimelineHelper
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
end
