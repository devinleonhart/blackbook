# frozen_string_literal: true

require "rails_helper"

RSpec.describe CalendarDate do
  describe ".valid?" do
    it "accepts a Gregorian leap day before 1582" do
      expect(described_class.valid?("1340-02-29")).to be(true)
    end

    it "refuses 29 February in a year that is not a leap year" do
      expect(described_class.valid?("2299-02-29")).to be(false)
      expect(described_class.valid?("1300-02-29")).to be(false)
    end

    it "accepts 29 February in a year divisible by 400" do
      expect(described_class.valid?("2000-02-29")).to be(true)
    end

    it "refuses a month or day that does not exist" do
      expect(described_class.valid?("2300-13-01")).to be(false)
      expect(described_class.valid?("2300-04-31")).to be(false)
    end

    it "refuses anything not written YYYY-MM-DD" do
      ["2300-9-25", "25-09-2300", "2300/09/25", "", nil, 2300].each do |value|
        expect(described_class.valid?(value)).to be(false), value.inspect
      end
    end
  end

  describe ".shift" do
    it "moves a date by days across a month and a year" do
      expect(described_class.shift("2299-12-31", 1)).to eq("2300-01-01")
      expect(described_class.shift("1340-03-01", -1)).to eq("1340-02-29")
    end
  end

  describe ".days_between" do
    it "counts the days from the first date to the last" do
      expect(described_class.days_between("2294-06-10", "2294-08-09")).to eq(60)
    end
  end
end
