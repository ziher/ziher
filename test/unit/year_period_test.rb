require 'test_helper'

class YearPeriodTest < ActiveSupport::TestCase
  test "should give the period between the two dates" do
    assert_equal Date.new(2012, 3, 24)..Date.new(2012, 10, 31), YearPeriod.parse(2012, "2012-03-24", "2012-10-31")
    assert_equal Date.new(2012, 2, 29)..Date.new(2012, 2, 29), YearPeriod.parse(2012, "2012-02-29", "2012-02-29")
  end

  test "date that is not given should be the beginning or the end of the year" do
    assert_equal Date.new(2012, 1, 1)..Date.new(2012, 10, 31), YearPeriod.parse(2012, nil, "2012-10-31")
    assert_equal Date.new(2012, 11, 1)..Date.new(2012, 12, 31), YearPeriod.parse(2012, "2012-11-01", "")
  end

  test "should not give a period for wrong dates" do
    assert_nil YearPeriod.parse(2012, "wczoraj", "2012-10-31")
    assert_nil YearPeriod.parse(2012, "2012-02-30", "2012-10-31")
    assert_nil YearPeriod.parse(2012, ["2012-01-01"], "2012-10-31")
    assert_nil YearPeriod.parse(2012, "2012-03-251", "2012-10-31")
    assert_nil YearPeriod.parse(2012, "2012-3-5", "2012-10-31")
    assert_nil YearPeriod.parse(2012, "2011-12-31", "2012-10-31")
    assert_nil YearPeriod.parse(2012, "2012-01-01", "2013-01-01")
    assert_nil YearPeriod.parse(2012, "2012-03-25", "2012-03-24")
  end

  test "should give the whole year" do
    assert_equal Date.new(2012, 1, 1)..Date.new(2012, 12, 31), YearPeriod.whole_year(2012)
    assert_equal({ :from => "2012-01-01", :to => "2012-12-31" }, YearPeriod.to_params(YearPeriod.whole_year(2012)))
  end

  test "should tell the whole year from a part of it" do
    assert YearPeriod.whole_year?(Date.new(2012, 1, 1)..Date.new(2012, 12, 31))
    assert_not YearPeriod.whole_year?(Date.new(2012, 1, 1)..Date.new(2012, 12, 30))
    assert_not YearPeriod.whole_year?(Date.new(2012, 1, 2)..Date.new(2012, 12, 31))
  end

  test "should give the params of the period back" do
    period = YearPeriod.parse(2012, "2012-03-24", "2012-10-31")

    assert_equal({ :from => "2012-03-24", :to => "2012-10-31" }, YearPeriod.to_params(period))
  end
end
