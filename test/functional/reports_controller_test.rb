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
end
