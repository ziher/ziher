require 'test_helper'

class JournalTotalsTest < ActiveSupport::TestCase
  setup do
    @journal = journals(:finance_2012)
    @grant = grants(:one)
    @first_part = Date.new(2012, 1, 1)..Date.new(2012, 3, 24)
    @second_part = Date.new(2012, 3, 25)..Date.new(2012, 12, 31)
  end

  test "whole year should have the balances and the sums of the journal" do
    totals = JournalTotals.new(@journal)

    assert_equal @journal.initial_balance, totals.initial_balance
    assert_equal @journal.initial_balance_one_percent, totals.initial_balance_one_percent
    assert_equal @journal.initial_balance_for_grant(@grant), totals.initial_balance_for_grant(@grant)

    assert_equal @journal.get_income_sum, totals.get_income_sum
    assert_equal @journal.get_expense_sum, totals.get_expense_sum
    assert_equal @journal.get_expense_sum_one_percent, totals.get_expense_sum_one_percent
    assert_equal @journal.get_expense_sum_for_grant(@grant), totals.get_expense_sum_for_grant(@grant)
    assert_equal @journal.get_sum_for_category(categories(:five)), totals.get_sum_for_category(categories(:five))
    assert_equal @journal.get_sum_one_percent_for_category(categories(:five)), totals.get_sum_one_percent_for_category(categories(:five))
    assert_equal @journal.get_sum_for_grant_in_category(@grant, categories(:five)), totals.get_sum_for_grant_in_category(@grant, categories(:five))

    assert_equal @journal.get_final_balance, totals.get_final_balance
    assert_equal @journal.get_final_balance_one_percent, totals.get_final_balance_one_percent
    assert_equal @journal.get_final_balance_for_grant(@grant), totals.get_final_balance_for_grant(@grant)

    assert_equal BigDecimal("303.56"), totals.get_expense_sum
    assert_equal BigDecimal("66.44"), totals.get_final_balance
  end

  test "part that begins with the year should start with the initial balances of the journal" do
    totals = JournalTotals.new(@journal, @first_part)

    assert_equal 200, totals.initial_balance
    assert_equal 0, totals.initial_balance_one_percent
    assert_equal 25, totals.initial_balance_for_grant(@grant)
  end

  test "part of the year should count only its entries" do
    totals = JournalTotals.new(@journal, @first_part)

    assert_equal 0, totals.get_income_sum
    assert_equal BigDecimal("303.56"), totals.get_expense_sum
    assert_equal BigDecimal("19.98"), totals.get_expense_sum_one_percent
    assert_equal BigDecimal("19.98"), totals.get_expense_sum_for_grant(@grant)
    assert_equal 150, totals.get_sum_for_category(categories(:five))
    assert_equal BigDecimal("9.99"), totals.get_sum_one_percent_for_category(categories(:five))
    assert_equal BigDecimal("9.99"), totals.get_sum_for_grant_in_category(@grant, categories(:five))
    assert_equal 0, totals.get_sum_for_category(categories(:ten))

    totals = JournalTotals.new(@journal, @second_part)

    assert_equal 170, totals.get_income_sum
    assert_equal 0, totals.get_expense_sum
    assert_equal 0, totals.get_expense_sum_one_percent
    assert_equal 0, totals.get_expense_sum_for_grant(@grant)
    assert_equal 0, totals.get_sum_for_category(categories(:five))
    assert_equal 0, totals.get_sum_one_percent_for_category(categories(:five))
    assert_equal 0, totals.get_sum_for_grant_in_category(@grant, categories(:five))
    assert_equal 150, totals.get_sum_for_category(categories(:ten))
  end

  test "part of the year should end with the balances from its last day" do
    totals = JournalTotals.new(@journal, @first_part)

    assert_equal BigDecimal("-103.56"), totals.get_final_balance
    assert_equal BigDecimal("-19.98"), totals.get_final_balance_one_percent
    assert_equal BigDecimal("5.02"), totals.get_final_balance_for_grant(@grant)
  end

  test "part of the year should start with the final balances of the part before it" do
    first = JournalTotals.new(@journal, @first_part)
    second = JournalTotals.new(@journal, @second_part)

    assert_equal first.get_final_balance, second.initial_balance
    assert_equal first.get_final_balance_one_percent, second.initial_balance_one_percent
    assert_equal first.get_final_balance_for_grant(@grant), second.initial_balance_for_grant(@grant)

    assert_equal @journal.get_final_balance, second.get_final_balance
    assert_equal @journal.get_final_balance_one_percent, second.get_final_balance_one_percent
    assert_equal @journal.get_final_balance_for_grant(@grant), second.get_final_balance_for_grant(@grant)
  end

  test "one day should count the entries from that day" do
    day = Date.new(2012, 3, 25)
    totals = JournalTotals.new(@journal, day..day)

    assert_equal BigDecimal("-103.56"), totals.initial_balance
    assert_equal 170, totals.get_income_sum
    assert_equal 0, totals.get_expense_sum
    assert_equal BigDecimal("66.44"), totals.get_final_balance
  end
end
