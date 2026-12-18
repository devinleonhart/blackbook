# frozen_string_literal: true

require "rails_helper"

RSpec.describe TimelineHelper, type: :helper do
  def event(start_date, end_date = nil)
    Event.new(start_date:, end_date:)
  end

  it "writes a day and month, and the year without leading zeros" do
    expect(helper.timeline_day("1341-06-04")).to eq("4 Jun")
    expect(helper.timeline_year("0950-01-01")).to eq("950")
  end

  it "shows the end with its year only when the year differs" do
    expect(helper.timeline_end(event("2300-08-20", "2300-08-27"))).to eq("→ 27 Aug")
    expect(helper.timeline_end(event("2290-01-31", "2295-01-28"))).to eq("→ 28 Jan 2295")
  end

  it "shows no end or length for a one-day event" do
    expect(helper.timeline_end(event("2300-08-20"))).to be_nil
    expect(helper.timeline_end(event("2300-08-20", "2300-08-20"))).to be_nil
    expect(helper.timeline_length(event("2300-08-20"))).to be_nil
  end

  it "gives the length in days, months or years, counting both ends" do
    expect(helper.timeline_length(event("2300-08-20", "2300-08-27"))).to eq("8 days")
    expect(helper.timeline_length(event("2284-05-18", "2285-07-20"))).to eq("14 months")
    expect(helper.timeline_length(event("2290-01-31", "2295-01-28"))).to eq("5 years")
  end
end
