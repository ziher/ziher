# encoding: utf-8
require 'test_helper'

class ReportsControllerTest < ActionDispatch::IntegrationTest
  include ActionView::Helpers::NumberHelper

  setup do
    sign_in users(:admin)
  end

  test "all finance one percent csv should export balances of every unit" do
    #when
    get all_finance_one_percent_report_path(:format => :csv, :year => 2012)

    #then
    # journal finance_2012 has no initial 1,5%, spends 2 x 9.99 of 1,5% and gets 20.00 of 1,5%
    assert_response :success
    row = all_finance_csv_row(units(:troop_1zgm), "ks. finansowa")
    assert_equal number_with_precision(0, :precision => 2), row["Saldo początkowe"]
    assert_equal number_with_precision(19.98, :precision => 2), row["Razem wydatki"]
    assert_equal number_with_precision(0.02, :precision => 2), row["Saldo końcowe"]
  end

  test "all finance grants csv should export balances of every unit" do
    #when
    get all_finance_grants_report_path(:format => :csv, :year => 2012, :grant_id => grants(:one).id)

    #then
    # journal finance_2012 starts with 25.00 of the grant and spends 2 x 9.99 of it
    assert_response :success
    row = all_finance_csv_row(units(:troop_1zgm), "ks. finansowa")
    assert_equal number_with_precision(25, :precision => 2), row["Saldo początkowe"]
    assert_equal number_with_precision(19.98, :precision => 2), row["Razem wydatki"]
    assert_equal number_with_precision(5.02, :precision => 2), row["Saldo końcowe"]
  end

  test "detailed all finance csv should export one percent part of an expense entry" do
    #given
    entry = entries(:expense_one)
    expected_one_percent = number_with_precision(entry.items.sum { |item| item.amount_one_percent || 0 }, :precision => 2)
    assert_not_equal "0.00", expected_one_percent

    #when
    get all_finance_detailed_report_path(:format => :csv, :year => entry.journal.year)

    #then
    assert_response :success
    rows = response.body.split("\n").map { |line| line.split("\t") }
    header = rows.first
    one_percent_column = header.index("Wydatki razem 1,5%")
    assert_not_nil one_percent_column, "csv header should contain 'Wydatki razem 1,5%' column: #{header.inspect}"

    entry_row = rows.find { |row| row[header.index("Opis")] == entry.name }
    assert_not_nil entry_row, "csv should contain a row for entry #{entry.name}"
    assert_equal expected_one_percent, entry_row[one_percent_column]
  end

  # Journal finance_2012 of troop_1zgm starts with 200.00, spends 303.56 (in that 19.98 of 1,5%
  # and 19.98 of every grant) on 2012-03-24 and gets 170.00 (in that 20.00 of 1,5%) on 2012-03-25.
  # The periods below split the year between these two days.
  FIRST_PERIOD = { :from => "2012-01-01", :to => "2012-03-24" }
  SECOND_PERIOD = { :from => "2012-03-25", :to => "2012-12-31" }

  test "finance report for the whole year should not change" do
    assert_equal [amount(200), amount(66.44)], finance_journal_balances(finance_report_path(report_params))
  end

  test "finance report for a period should count only the entries from the period" do
    assert_equal [amount(200), amount(-103.56)], finance_journal_balances(finance_report_path(report_params(FIRST_PERIOD)))
    assert_equal [amount(-103.56), amount(66.44)], finance_journal_balances(finance_report_path(report_params(SECOND_PERIOD)))
  end

  test "one percent finance report for a period should count only the entries from the period" do
    assert_equal [amount(0), amount(0.02)], finance_journal_balances(finance_one_percent_report_path(report_params))
    assert_equal [amount(0), amount(-19.98)], finance_journal_balances(finance_one_percent_report_path(report_params(FIRST_PERIOD)))
    assert_equal [amount(-19.98), amount(0.02)], finance_journal_balances(finance_one_percent_report_path(report_params(SECOND_PERIOD)))
  end

  test "grant finance report for a period should count only the entries from the period" do
    grant = { :grant_id => grants(:one).id }

    assert_equal [amount(25), amount(5.02)], finance_journal_balances(finance_grants_report_path(report_params(grant)))
    assert_equal [amount(25), amount(5.02)], finance_journal_balances(finance_grants_report_path(report_params(grant.merge(FIRST_PERIOD))))
    assert_equal [amount(5.02), amount(5.02)], finance_journal_balances(finance_grants_report_path(report_params(grant.merge(SECOND_PERIOD))))
  end

  test "all finance report for a period should count only the entries from the period" do
    # journal two2012f of the other unit has no entries and no initial balance, so the totals are the same
    assert_equal [amount(200), amount(66.44)], finance_journal_balances(all_finance_report_path(:year => 2012))
    assert_equal [amount(200), amount(-103.56)], finance_journal_balances(all_finance_report_path({ :year => 2012 }.merge(FIRST_PERIOD)))
    assert_equal [amount(-103.56), amount(66.44)], finance_journal_balances(all_finance_report_path({ :year => 2012 }.merge(SECOND_PERIOD)))
  end

  test "all finance csv for a period should count only the entries from the period" do
    #when
    get all_finance_report_path({ :format => :csv, :year => 2012 }.merge(SECOND_PERIOD))

    #then
    assert_response :success
    assert_includes response.headers['Content-Disposition'], "_za_2012_od_2012-03-25_do_2012-12-31.csv"

    row = all_finance_csv_row(units(:troop_1zgm), "ks. finansowa")
    assert_equal number_with_precision(-103.56, :precision => 2), row["Saldo początkowe z dnia 2012-03-25"]
    assert_equal number_with_precision(0, :precision => 2), row["Razem wydatki"]
    assert_equal number_with_precision(66.44, :precision => 2), row["Saldo końcowe na dzień 2012-12-31"]
  end

  test "all finance one percent csv for a period should count only the entries from the period" do
    get all_finance_one_percent_report_path({ :format => :csv, :year => 2012 }.merge(SECOND_PERIOD))

    assert_response :success
    row = all_finance_csv_row(units(:troop_1zgm), "ks. finansowa")
    assert_equal number_with_precision(-19.98, :precision => 2), row["Saldo początkowe z dnia 2012-03-25"]
    assert_equal number_with_precision(0, :precision => 2), row["Razem wydatki"]
    assert_equal number_with_precision(0.02, :precision => 2), row["Saldo końcowe na dzień 2012-12-31"]
  end

  test "all finance grants csv for a period should count only the entries from the period" do
    get all_finance_grants_report_path({ :format => :csv, :year => 2012, :grant_id => grants(:one).id }.merge(SECOND_PERIOD))

    assert_response :success
    row = all_finance_csv_row(units(:troop_1zgm), "ks. finansowa")
    assert_equal number_with_precision(5.02, :precision => 2), row["Saldo początkowe z dnia 2012-03-25"]
    assert_equal number_with_precision(0, :precision => 2), row["Razem wydatki"]
    assert_equal number_with_precision(5.02, :precision => 2), row["Saldo końcowe na dzień 2012-12-31"]
  end

  test "detailed all finance csv for a period should start with the balance from the day before the period" do
    #given
    journal = journals(:finance_2012)

    #when
    get all_finance_detailed_report_path({ :format => :csv, :year => 2012 }.merge(SECOND_PERIOD))

    #then
    assert_response :success
    assert_includes response.headers['Content-Disposition'], "_za_2012_od_2012-03-25_do_2012-12-31.csv"

    rows = response.body.split("\n").map { |line| line.split("\t") }
    header = rows.first
    journal_rows = rows.select { |row| row[header.index("Numer książki")] == journal.id.to_s }

    assert_equal ["saldo początkowe", entries(:income_one).name], journal_rows.map { |row| row[header.index("Opis")] }

    initial_balance_row = journal_rows.first
    assert_equal "2012-03-25", initial_balance_row[header.index("Data")]
    assert_equal number_with_precision(-103.56, :precision => 2), initial_balance_row[header.index("Wpływy razem")]
    assert_equal number_with_precision(-19.98, :precision => 2), initial_balance_row[header.index(categories(:two_one_percent).name)]
  end

  test "report for a period should show the period and keep it in the links" do
    #when
    get finance_report_path(report_params(SECOND_PERIOD))

    #then
    assert_response :success
    assert_includes response.body, "Saldo początkowe z dnia 2012-03-25"
    assert_includes response.body, "Saldo na dzień 2012-12-31"
    assert_select "a[href*='.pdf'][href*='from=2012-03-25'][href*='to=2012-12-31']"
    assert_select "form.report-period input[name=from][value='2012-03-25']"
    assert_select "form.report-period input[name=to][value='2012-12-31']"
  end

  test "period given as the whole year should be just the whole year" do
    #when
    get finance_report_path(report_params(:from => "2012-01-01", :to => "2012-12-31"))

    #then
    assert_response :success
    assert_select "a[href*='from=']", false
  end

  test "should not show report for a period outside of the selected year" do
    #when
    get finance_report_path(report_params(:from => "2011-12-01", :to => "2012-03-24"))

    #then
    assert_redirected_to finance_report_path(report_params)
    assert_not_nil flash[:wrong_period]
  end

  test "should not show report for a period ending before it starts" do
    get finance_report_path(report_params(:from => "2012-03-25", :to => "2012-03-24"))

    assert_redirected_to finance_report_path(report_params)
    assert_not_nil flash[:wrong_period]
  end

  test "should not show report for a period that is not a date" do
    get finance_report_path(report_params(:from => "wczoraj"))

    assert_redirected_to finance_report_path(report_params)
    assert_not_nil flash[:wrong_period]
  end

  test "should not show report for a period with anything after the date" do
    # Date.strptime would take these for 2012-03-25 and 2012-03-05
    ["2012-03-25T12:00", "2012-03-251", "2012-3-5", "2012-03-25 "].each do |from|
      get finance_report_path(report_params(:from => from, :to => "2012-12-31"))

      assert_redirected_to finance_report_path(report_params), "period from #{from.inspect} should be rejected"
      assert_not_nil flash[:wrong_period]
    end
  end

  test "should not show report for a period when the year is not a year" do
    # year 0 exists for Ruby, so the dates below are in the "selected year"
    get finance_report_path(report_params(:year => 0, :from => "0000-01-01", :to => "0000-03-31"))
    assert_response :redirect
    assert_not_nil flash[:wrong_period]

    get finance_report_path(report_params(:year => "2012abc", :from => "2012-01-01", :to => "2012-03-24"))
    assert_response :redirect
    assert_not_nil flash[:wrong_period]
  end

  test "should not export csv for a period when the year is not a year" do
    get all_finance_report_path(:format => :csv, :year => ["2012"], :from => "0000-01-01", :to => "0000-03-31")

    assert_response :bad_request
  end

  test "report for a period should keep the unit and the grant in the form and in the links" do
    #given
    unit = units(:troop_1zgm)
    grant = grants(:one)

    #when
    get finance_grants_report_path(report_params(SECOND_PERIOD.merge(:grant_id => grant.id)))

    #then
    assert_response :success
    assert_select "form input[type=hidden][name=year][value='2012']"
    assert_select "form input[type=hidden][name=unit_id][value='#{unit.id}']"
    assert_select "form input[type=hidden][name=grant_id][value='#{grant.id}']"
    assert_select "a[href*='.pdf'][href*='from=2012-03-25'][href*='unit_id=#{unit.id}'][href*='grant_id=#{grant.id}']"
    assert_includes response.body, "?unit_id=\" + unit_id + \"&from=2012-03-25&grant_id=#{grant.id}&to=2012-12-31&year=2012\""
    assert_includes response.body, "?grant_id=\" + grant_id + \"&from=2012-03-25&to=2012-12-31&unit_id=#{unit.id}&year=2012\""
  end

  test "dates of the period should be buttons with the day and the month" do
    #when
    get finance_report_path(report_params)

    #then
    assert_response :success
    # the whole year: from 1 January to 31 December
    assert_period_date :from, "2012-01-01", "1 stycznia"
    assert_period_date :to, "2012-12-31", "31 grudnia"

    assert_select "label[for=report_period_from]", :text => "Okres od"
    assert_select "label[for=report_period_to]", :text => "do"
    # the calendars are limited to the selected year
    assert_select "form.report-period input[name=from][data-min='2012-01-01'][data-max='2012-12-31']"
    assert_select "form.report-period input[name=to][data-min='2012-01-01'][data-max='2012-12-31']"

    #when
    get finance_report_path(report_params(:from => "2012-11-01", :to => "2012-12-31"))

    #then
    assert_period_date :from, "2012-11-01", "1 listopada"
    assert_period_date :to, "2012-12-31", "31 grudnia"
  end

  test "dates of the period should be any days of the selected year" do
    #when
    get finance_report_path(report_params(:from => "2012-02-29", :to => "2012-10-15"))

    #then
    assert_period_date :from, "2012-02-29", "29 lutego"
    assert_period_date :to, "2012-10-15", "15 października"

    #when
    get finance_report_path(report_params(:from => "2012-03-24", :to => "2012-03-24"))

    #then
    assert_period_date :from, "2012-03-24", "24 marca"
    assert_period_date :to, "2012-03-24", "24 marca"
  end

  test "report for a part of the year should say so in the line of its period" do
    #when
    get finance_report_path(report_params)

    #then
    assert_response :success
    assert_select ".report-period-label", 0

    #when
    get finance_report_path(report_params(SECOND_PERIOD))

    #then
    assert_select ".report-period-label", :text => "część roku: od 2012-03-25 do 2012-12-31"

    # also on a report opened without a period, which shows the remembered one
    get finance_one_percent_report_path
    assert_select ".report-period-label", :text => "część roku: od 2012-03-25 do 2012-12-31"

    get all_finance_report_path
    assert_select ".report-period-label", :text => "część roku: od 2012-03-25 do 2012-12-31"

    # the whole year chosen in the lists
    get all_finance_report_path(:year => 2012, :from => "2012-01-01", :to => "2012-12-31")
    assert_select ".report-period-label", 0
  end

  REPORT_LIST_FUNCTIONS = { "Dotacja" => "reloadForGrant", "Jednostka" => "reloadForUnit", "Rok" => "reloadForYear" }

  test "unit reports should have the print button and the lists in one line, like a journal" do
    #given
    grant = grants(:one)
    Category.create_income_from_grant_for_year(2012, grant)

    #then
    get finance_report_path(report_params)
    assert_report_top ["finance_report.pdf"], "Jednostka" => "col-md-10", "Rok" => "col-md-2"

    get finance_one_percent_report_path(report_params)
    assert_report_top ["finance_one_percent_report.pdf"], "Jednostka" => "col-md-10", "Rok" => "col-md-2"

    get finance_grants_report_path(report_params(:grant_id => grant.id))
    assert_report_top ["finance_grants_report.pdf"], "Dotacja" => "col-md-3", "Jednostka" => "col-md-7", "Rok" => "col-md-2"
    assert_select "select[aria-label='Dotacja'] > option[selected][value='#{grant.id}']", :text => grant.name

    get finance_report_path(report_params(SECOND_PERIOD))
    assert_period_label_in_period_line
  end

  test "all units reports should have the buttons and the year in one line, like a journal" do
    #given
    grant = grants(:one)
    Category.create_income_from_grant_for_year(2012, grant)
    detailed_csv = "all_finance_detailed_report.csv"

    #then
    get all_finance_report_path(:year => 2012)
    assert_report_top ["all_finance_report.pdf", "all_finance_report.csv", detailed_csv], "Rok" => "col-md-2"
    assert_select "div.col-md-3.col-md-offset-7 + div.col-md-2 > select[aria-label='Rok']", 1

    get all_finance_one_percent_report_path(:year => 2012)
    assert_report_top ["all_finance_one_percent_report.pdf", "all_finance_one_percent_report.csv", detailed_csv], "Rok" => "col-md-2"
    assert_select "div.col-md-3.col-md-offset-7 + div.col-md-2 > select[aria-label='Rok']", 1

    get all_finance_grants_report_path(:year => 2012, :grant_id => grant.id)
    assert_report_top ["all_finance_grants_report.pdf", "all_finance_grants_report.csv", detailed_csv], "Dotacja" => "col-md-3 col-md-offset-7", "Rok" => "col-md-2"
    assert_select "select[aria-label='Dotacja'] > option[selected][value='#{grant.id}']", :text => grant.name

    get all_finance_report_path({ :year => 2012 }.merge(SECOND_PERIOD))
    assert_period_label_in_period_line
  end

  test "period should stay when another report is opened" do
    #given
    get finance_report_path(report_params(SECOND_PERIOD))

    #then
    # reports opened like from the menu, without a period
    assert_equal [amount(-19.98), amount(0.02)], finance_journal_balances(finance_one_percent_report_path)
    assert_select "form.report-period input[name=from][value='2012-03-25']"
    assert_select "a[href*='.pdf'][href*='from=2012-03-25'][href*='to=2012-12-31']"

    assert_equal [amount(-103.56), amount(66.44)], finance_journal_balances(all_finance_report_path)
    assert_equal [amount(-103.56), amount(66.44)], finance_journal_balances(finance_report_path)
  end

  test "period chosen on a page should not change an export without a period" do
    #given
    get all_finance_report_path({ :year => 2012 }.merge(SECOND_PERIOD))

    #when
    get all_finance_report_path(:format => :csv, :year => 2012)

    #then
    assert_response :success
    assert_includes response.headers['Content-Disposition'], "_za_2012.csv"
    assert_equal csv_amounts(200, 303.56, 66.44), all_finance_csv_balances(units(:troop_1zgm), "ks. finansowa")
  end

  test "period should be forgotten when the whole year is chosen" do
    #given
    get finance_report_path(report_params(SECOND_PERIOD))

    #when
    # what choosing 1 January and 31 December sends
    whole_year = report_params(:from => "2012-01-01", :to => "2012-12-31")
    assert_equal [amount(200), amount(66.44)], finance_journal_balances(finance_report_path(whole_year))

    #then
    assert_equal [amount(200), amount(66.44)], finance_journal_balances(finance_report_path)
    assert_equal [amount(0), amount(0.02)], finance_journal_balances(finance_one_percent_report_path)
  end

  test "period should be forgotten when the year changes" do
    #given
    get finance_report_path(report_params(SECOND_PERIOD))

    #when
    get finance_report_path(report_params(:year => 2011))

    #then
    assert_response :success
    assert_select "form.report-period input[name=from][value='2011-01-01']"
    assert_select "form.report-period input[name=to][value='2011-12-31']"

    assert_equal [amount(200), amount(66.44)], finance_journal_balances(finance_report_path(report_params))
  end

  test "period should be forgotten after a wrong period" do
    #given
    get finance_report_path(report_params(SECOND_PERIOD))

    #when
    get finance_report_path(report_params(:from => "wczoraj"))
    follow_redirect!

    #then
    assert_response :success
    assert_select "form.report-period input[name=from][value='2012-01-01']"
    assert_select "form.report-period input[name=to][value='2012-12-31']"
  end

  test "should not export csv for a wrong period" do
    get all_finance_report_path(:format => :csv, :year => 2012, :from => "2013-01-01")

    assert_response :bad_request
  end

  test "should not print pdf for a wrong period" do
    get finance_report_path(report_params(:format => :pdf, :from => "2013-01-01"))

    assert_response :bad_request
  end

  test "should print pdf for a period" do
    get finance_report_path(report_params(SECOND_PERIOD.merge(:format => :pdf)))

    assert_response :success
    assert_equal "application/pdf", response.media_type
  end

  test "period with only one date should reach the beginning or the end of the year" do
    assert_equal [amount(-103.56), amount(66.44)], finance_journal_balances(finance_report_path(report_params(:from => "2012-03-25")))
    assert_equal [amount(200), amount(-103.56)], finance_journal_balances(finance_report_path(report_params(:to => "2012-03-24")))
  end

  test "period should be checked against the year remembered in the session" do
    #given
    get finance_report_path(report_params)

    #then
    assert_equal [amount(-103.56), amount(66.44)], finance_journal_balances(finance_report_path(SECOND_PERIOD))

    get finance_report_path(:from => "2011-03-25", :to => "2011-12-31")
    assert_response :redirect
    assert_not_nil flash[:wrong_period]
  end

  test "finance report for a one day period should count only the entries from that day" do
    assert_equal [amount(200), amount(-103.56)], finance_journal_balances(finance_report_path(report_params(:from => "2012-03-24", :to => "2012-03-24")))
    assert_equal [amount(-103.56), amount(66.44)], finance_journal_balances(finance_report_path(report_params(:from => "2012-03-25", :to => "2012-03-25")))
    assert_equal [amount(66.44), amount(66.44)], finance_journal_balances(finance_report_path(report_params(:from => "2012-03-26", :to => "2012-03-26")))
  end

  # Both dates of a period are counted: the entries from its first day and from its last day are in.
  ONE_DAY = { :from => "2012-03-24", :to => "2012-03-24" }
  NEXT_DAY = { :from => "2012-03-25", :to => "2012-03-25" }
  BOTH_DAYS = { :from => "2012-03-24", :to => "2012-03-25" }

  test "period should count the entries from its first and its last day" do
    # expenses are from 2012-03-24, the income is from 2012-03-25
    assert_equal [amount(200), amount(66.44)], finance_journal_balances(finance_report_path(report_params(BOTH_DAYS)))
    assert_equal [amount(0), amount(0.02)], finance_journal_balances(finance_one_percent_report_path(report_params(BOTH_DAYS)))

    get finance_report_path(report_params(ONE_DAY))
    assert_includes response.body, "Saldo początkowe z dnia 2012-03-24"
    assert_includes response.body, "Saldo na dzień 2012-03-24"
  end

  test "one percent and grant finance reports for a one day period should count only the entries from that day" do
    grant = { :grant_id => grants(:one).id }

    assert_equal [amount(0), amount(-19.98)], finance_journal_balances(finance_one_percent_report_path(report_params(ONE_DAY)))
    assert_equal [amount(-19.98), amount(0.02)], finance_journal_balances(finance_one_percent_report_path(report_params(NEXT_DAY)))

    assert_equal [amount(25), amount(5.02)], finance_journal_balances(finance_grants_report_path(report_params(ONE_DAY.merge(grant))))
    assert_equal [amount(5.02), amount(5.02)], finance_journal_balances(finance_grants_report_path(report_params(NEXT_DAY.merge(grant))))
  end

  test "one day period on the first and on the last day of the year should count the entries from that day" do
    #given
    create_entry(journals(:finance_2012), "2012-01-01", categories(:ten) => 5)
    create_entry(journals(:finance_2012), "2012-12-31", categories(:five) => 7)

    #then
    # 200.00 + 5.00 on the first day, then -303.56 + 170.00, then -7.00 on the last day
    assert_equal [amount(200), amount(205)], finance_journal_balances(finance_report_path(report_params(:from => "2012-01-01", :to => "2012-01-01")))
    assert_equal [amount(71.44), amount(64.44)], finance_journal_balances(finance_report_path(report_params(:from => "2012-12-31", :to => "2012-12-31")))
    assert_equal [amount(205), amount(71.44)], finance_journal_balances(finance_report_path(report_params(:from => "2012-01-02", :to => "2012-12-30")))
  end

  test "all finance csv for a one day period should count only the entries from that day" do
    #when
    get all_finance_report_path({ :format => :csv, :year => 2012 }.merge(ONE_DAY))

    #then
    assert_response :success
    assert_includes response.headers['Content-Disposition'], "_za_2012_od_2012-03-24_do_2012-03-24.csv"
    row = all_finance_csv_row(units(:troop_1zgm), "ks. finansowa")
    assert_equal number_with_precision(200, :precision => 2), row["Saldo początkowe z dnia 2012-03-24"]
    assert_equal number_with_precision(200, :precision => 2), row["Razem wpływy"]
    assert_equal number_with_precision(303.56, :precision => 2), row["Razem wydatki"]
    assert_equal number_with_precision(-103.56, :precision => 2), row["Saldo końcowe na dzień 2012-03-24"]
  end

  test "detailed all finance csv for a one day period should have only the entries from that day" do
    #given
    journal = journals(:finance_2012)

    #when
    get all_finance_detailed_report_path({ :format => :csv, :year => 2012 }.merge(ONE_DAY))

    #then
    assert_response :success
    rows = response.body.split("\n").map { |line| line.split("\t") }
    header = rows.first
    journal_rows = rows.select { |row| row[header.index("Numer książki")] == journal.id.to_s }

    assert_equal ["saldo początkowe", entries(:expense_one).name, entries(:expense_two).name].sort, journal_rows.map { |row| row[header.index("Opis")] }.sort
    assert_equal ["2012-03-24"], journal_rows.map { |row| row[header.index("Data")] }.uniq
    assert_equal number_with_precision(200, :precision => 2), journal_rows.first[header.index("Wpływy razem")]
  end

  test "finance report for a period should count the bank journal" do
    #given
    add_entries_to_other_journals

    #then
    assert_equal [amount(50), amount(20)], report_balances(finance_report_path(report_params))[:bank]
    assert_equal [amount(50), amount(10)], report_balances(finance_report_path(report_params(FIRST_PERIOD)))[:bank]
    assert_equal [amount(10), amount(20)], report_balances(finance_report_path(report_params(SECOND_PERIOD)))[:bank]
  end

  test "all finance report for a period should sum the journals of all units" do
    #given
    add_entries_to_other_journals

    #when
    first_period = report_balances(all_finance_report_path({ :year => 2012 }.merge(FIRST_PERIOD)))
    second_period = report_balances(all_finance_report_path({ :year => 2012 }.merge(SECOND_PERIOD)))

    #then
    # finance journals: 200.00 + 30.00 at the beginning, -103.56 + 35.00 between the periods, 66.44 + 28.00 at the end
    assert_equal [amount(230), amount(-68.56)], first_period[:finance]
    assert_equal [amount(-68.56), amount(94.44)], second_period[:finance]
    assert_equal [amount(50), amount(10)], first_period[:bank]
    assert_equal [amount(10), amount(20)], second_period[:bank]
  end

  test "all finance csv for a period should have a row for every journal of every unit" do
    #given
    add_entries_to_other_journals

    #when
    get all_finance_report_path({ :format => :csv, :year => 2012 }.merge(SECOND_PERIOD))

    #then
    assert_response :success
    assert_equal csv_amounts(-103.56, 0, 66.44), all_finance_csv_balances(units(:troop_1zgm), "ks. finansowa")
    assert_equal csv_amounts(10, 0, 20), all_finance_csv_balances(units(:troop_1zgm), "ks. bankowa")
    assert_equal csv_amounts(35, 7, 28), all_finance_csv_balances(units(:troop_2zgm), "ks. finansowa")
    assert_equal csv_amounts(0, 0, 0), all_finance_csv_balances(units(:troop_2zgm), "ks. bankowa")
  end

  test "detailed all finance csv for a period should cover all journals" do
    #given
    add_entries_to_other_journals

    #when
    get all_finance_detailed_report_path({ :format => :csv, :year => 2012 }.merge(FIRST_PERIOD))

    #then
    assert_response :success
    rows = response.body.split("\n").map { |line| line.split("\t") }
    header = rows.first
    journal_rows = lambda { |journal| rows.select { |row| row[header.index("Numer książki")] == journal.id.to_s } }

    # a period starting with the year starts with the initial balance of the journal
    finance_rows = journal_rows.call(journals(:finance_2012))
    assert_equal ["saldo początkowe", entries(:expense_one).name, entries(:expense_two).name].sort, finance_rows.map { |row| row[header.index("Opis")] }.sort
    assert_equal "2012-01-01", finance_rows.first[header.index("Data")]
    assert_equal number_with_precision(200, :precision => 2), finance_rows.first[header.index("Wpływy razem")]

    bank_rows = journal_rows.call(journals(:bank_2012))
    assert_equal ["saldo początkowe", "entry 2012-03-24"], bank_rows.map { |row| row[header.index("Opis")] }
    assert_equal number_with_precision(50, :precision => 2), bank_rows.first[header.index("Wpływy razem")]

    other_unit_rows = journal_rows.call(journals(:two2012f))
    assert_equal ["saldo początkowe", "entry 2012-02-01"], other_unit_rows.map { |row| row[header.index("Opis")] }
    assert_equal number_with_precision(30, :precision => 2), other_unit_rows.first[header.index("Wpływy razem")]
  end

  test "grant finance report for a period should count the income of the grant" do
    #given
    grant = grants(:one)
    grant_category = Category.create_income_from_grant_for_year(2012, grant)
    assert grant_category.persisted?, grant_category.errors.full_messages.join(", ")
    create_entry(journals(:finance_2012), "2012-03-25", grant_category => 10)

    #then
    # 25.00 at the beginning, 19.98 spent on 2012-03-24, 10.00 received on 2012-03-25
    assert_equal [amount(25), amount(15.02)], finance_journal_balances(finance_grants_report_path(report_params(:grant_id => grant.id)))
    assert_equal [amount(25), amount(5.02)], finance_journal_balances(finance_grants_report_path(report_params(FIRST_PERIOD.merge(:grant_id => grant.id))))
    assert_equal [amount(5.02), amount(15.02)], finance_journal_balances(finance_grants_report_path(report_params(SECOND_PERIOD.merge(:grant_id => grant.id))))

    # the other grant got nothing
    assert_equal [amount(5.02), amount(5.02)], finance_journal_balances(finance_grants_report_path(report_params(SECOND_PERIOD.merge(:grant_id => grants(:two).id))))
  end

  test "all finance report for a period should keep the period in the links" do
    #when
    get all_finance_report_path({ :year => 2012 }.merge(SECOND_PERIOD))

    #then
    assert_response :success
    period = "[href*='from=2012-03-25'][href*='to=2012-12-31'][href*='year=2012']"
    assert_select "a[href*='all_finance_report.pdf']#{period}"
    assert_select "a[href*='all_finance_report.csv']#{period}"
    assert_select "a[href*='all_finance_detailed_report.csv']#{period}"
  end

  test "csv for a period given as the whole year should be named like the whole year" do
    get all_finance_report_path(:format => :csv, :year => 2012, :from => "2012-01-01", :to => "2012-12-31")

    assert_response :success
    assert_includes response.headers['Content-Disposition'], "_za_2012.csv"
  end

  test "all finance csv should say in the headers which days the balances of a period are from" do
    #when
    get all_finance_report_path({ :format => :csv, :year => 2012 }.merge(SECOND_PERIOD))

    #then
    header = response.body.split("\n").first.split("\t")
    assert_includes header, "Saldo początkowe z dnia 2012-03-25"
    assert_includes header, "Saldo końcowe na dzień 2012-12-31"

    #when
    get all_finance_report_path(:format => :csv, :year => 2012)

    #then
    header = response.body.split("\n").first.split("\t")
    assert_includes header, "Saldo początkowe"
    assert_includes header, "Saldo końcowe"
  end

  test "report for a period in progress should end on the last day of the period" do
    Timecop.travel(Time.local(2012, 6, 15, 12, 0, 0)) do
      # the whole current year ends today
      get finance_report_path(report_params)
      assert_includes response.body, "Saldo na dzień 2012-06-15"

      # a period ends on its last day, just like the sums and the name of the csv file
      get finance_report_path(report_params(SECOND_PERIOD))
      assert_includes response.body, "Saldo początkowe z dnia 2012-03-25"
      assert_includes response.body, "Saldo na dzień 2012-12-31"
    end
  end

  test "user who cannot see the report should be told so also when the period is wrong" do
    #given
    sign_out :user
    sign_in users(:master_1zgm)

    #then
    get finance_report_path(report_params(:unit_id => units(:troop_2zgm).id, :from => "wczoraj"))
    assert_unauthorized

    get all_finance_report_path(:year => 2012, :from => "2013-01-01")
    assert_unauthorized

    get all_finance_report_path(:format => :csv, :year => 2012, :from => "2013-01-01")
    assert_unauthorized

    get all_finance_detailed_report_path(:format => :csv, :year => 2012, :from => "2013-01-01")
    assert_unauthorized
  end

  test "user should see report for a period only for own unit" do
    #given
    sign_out :user
    sign_in users(:master_1zgm)

    #then
    assert_equal [amount(-103.56), amount(66.44)], finance_journal_balances(finance_report_path(report_params(SECOND_PERIOD)))

    get finance_report_path(report_params(SECOND_PERIOD.merge(:unit_id => units(:troop_2zgm).id)))
    assert_unauthorized

    get all_finance_report_path({ :year => 2012 }.merge(SECOND_PERIOD))
    assert_unauthorized

    get all_finance_detailed_report_path({ :format => :csv, :year => 2012 }.merge(SECOND_PERIOD))
    assert_unauthorized
  end

  private

  # Row of the all finance csv for the unit and the journal type ("ks. finansowa" or "ks. bankowa"),
  # as a hash with the names of the columns as keys
  def all_finance_csv_row(unit, journal_type)
    rows = response.body.split("\n").map { |line| line.split("\t") }
    header = rows.first
    row = rows.find { |r| r[0] == unit.full_name && r[1] == journal_type }
    assert_not_nil row, "csv should contain a row for #{journal_type} of #{unit.full_name}"

    header.zip(row).to_h
  end

  def report_params(params = {})
    { :unit_id => units(:troop_1zgm).id, :year => 2012 }.merge(params)
  end

  def amount(value)
    "#{number_with_precision(value, :precision => 2)} zł"
  end

  # The date of the period (:from or :to) the form sends, and what its button shows
  def assert_period_date(edge, date, text)
    assert_select "form.report-period input[name=#{edge}][value='#{date}']"
    assert_select "button#report_period_#{edge}", :text => text
  end

  def assert_report_top(links, lists)
    assert_response :success
    assert_select "div.row > div.col-md-12:only-child > h3", 1

    buttons = "div.row > div.col-md-6:first-child"
    assert_select "#{buttons} > a.btn.btn-sm.btn-primary", links.size
    links.each { |link| assert_select "#{buttons} > a.btn[href*='/#{link}']", 1 }

    selects = css_select("#{buttons}:has(> a.btn) + div.col-md-6 > div.row > div > select")
    assert_equal lists.to_a, selects.map { |list| [list["aria-label"], list.parent["class"]] }
    selects.each do |list|
      assert_equal list["aria-label"], list["title"]
      assert_equal "padding: 0; width:100%;", list["style"]
      assert_match(/\A#{REPORT_LIST_FUNCTIONS.fetch(list["aria-label"])}\(/, list["onchange"])
    end
    assert_no_match(/Rok:|Dotacja:/, response.body)

    assert_select "div.row > div.col-md-6:first-child + div.col-md-6 > form.report-period", 1
  end

  def assert_period_label_in_period_line
    assert_response :success
    assert_select "div.row > div.col-md-6:first-child:has(> .report-period-label) + div.col-md-6 > form.report-period", 1
  end

  # Initial and final balance of the finance journal, as the report shows them
  def finance_journal_balances(path)
    report_balances(path)[:finance]
  end

  # Initial and final balances of the finance and the bank journal, as the report shows them
  def report_balances(path)
    get path
    assert_response :success

    rows = css_select("tr")
    initial_balances = rows.find { |row| row.css("td").first.to_s.include?("Saldo początkowe") }.css("td")
    final_balance = lambda do |journal_type|
      rows.find { |row| row.css("td").size == 4 && row.css("td").first.text.strip == journal_type }.css("td")[3].text.strip
    end

    { :finance => [initial_balances[1].text.strip, final_balance.call("ks. finansowa")],
      :bank => [initial_balances[2].text.strip, final_balance.call("ks. bankowa")] }
  end

  def csv_amounts(*values)
    values.map { |value| number_with_precision(value, :precision => 2) }
  end

  # Initial balance, sum of expenses and final balance from the row of the all finance csv
  def all_finance_csv_balances(unit, journal_type)
    row = all_finance_csv_row(unit, journal_type)

    # for a period the headers of the balances say which days the balances are from
    initial_balance = row.find { |column, _| column.start_with?("Saldo początkowe") }.last
    final_balance = row.find { |column, _| column.start_with?("Saldo końcowe") }.last

    [initial_balance, row["Razem wydatki"], final_balance]
  end

  # The fixtures have entries only in the finance journal of troop_1zgm. This gives the bank journal
  # of that unit and the finance journal of troop_2zgm initial balances and entries in both periods:
  #  bank journal of troop_1zgm:    50.00, -40.00 on 2012-03-24, +10.00 on 2012-03-25
  #  finance journal of troop_2zgm: 30.00,  +5.00 on 2012-02-01,  -7.00 on 2012-06-01
  def add_entries_to_other_journals
    bank_journal = journals(:bank_2012)
    bank_journal.update!(:initial_balance => 50)
    create_entry(bank_journal, "2012-03-24", categories(:five) => 40)
    create_entry(bank_journal, "2012-03-25", categories(:ten) => 10)

    other_unit_journal = journals(:two2012f)
    other_unit_journal.update!(:initial_balance => 30)
    create_entry(other_unit_journal, "2012-02-01", categories(:ten) => 5)
    create_entry(other_unit_journal, "2012-06-01", categories(:five) => 7)
  end

  # Creates an entry with an item for every given category
  def create_entry(journal, date, amounts)
    items = amounts.map { |category, amount| Item.new(:category => category, :amount => amount) }

    Entry.create!(:journal => journal, :date => date, :name => "entry #{date}", :document_number => "document number",
                  :is_expense => items.first.category.is_expense, :items => items)
  end
end
