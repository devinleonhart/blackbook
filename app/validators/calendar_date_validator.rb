# frozen_string_literal: true

# A YYYY-MM-DD date in the proleptic Gregorian calendar. Blank values are left to other validations.
class CalendarDateValidator < ActiveModel::EachValidator
  def validate_each(record, attribute, value)
    return if value.blank? || CalendarDate.valid?(value)

    record.errors.add(attribute, "must be a real date written YYYY-MM-DD")
  end
end
