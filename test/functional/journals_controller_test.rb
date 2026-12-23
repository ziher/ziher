# encoding: utf-8
include ActionView::Helpers::NumberHelper

require 'test_helper'

class JournalsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in users(:master_1zgm)
    @journal = journals(:finance_2012)
    @new_journal = Journal.new(:journal_type => journal_types(:bank), :year => 2014, :unit => units(:troop_1zgm))
  end

  test "should get index" do
    get journals_path
    assert_response :redirect
    assert_redirected_to "/ksiazka_finansowa"
  end

  test "index should redirect to journal" do
    journal_2011 = journals(:finance_2011)
    get journals_url, params: {:unit_id => journal_2011.unit.id, :journal_type_id => journal_2011.journal_type.id, :year => journal_2011.year}
    assert_redirected_to journal_2011
  end

  test "index should create journal if it doesn't exist" do
    assert_difference('Journal.count') do
      get journals_url, params: {:unit_id => @new_journal.unit.id, :journal_type_id => @new_journal.journal_type_id, :year => @new_journal.year}
    end
    assert_redirected_to Journal.last
  end

  test "should show dashes for empty items when showing all entries" do
    get journal_path(@journal)
    assert_select "td.income", "-"
    assert_select "td.expense", "-"
  end

  test "should show journal" do
    get journal_path(@journal)
    assert_response :success
  end

  test "should show initial balance" do
    get journal_path(@journal)
    assert_select "#initial-balance", /#{number_with_precision(@journal.initial_balance, :precision => 2)} zł/
    assert_select "#initial-balance", /(#{number_with_precision(@journal.initial_balance_one_percent, :precision => 2)} zł)/
  end

  test "should not have access to journal" do
    get journal_path(journals(:two2012f))
    assert_unauthorized
  end

  test "should show alert for negative balance" do
    #given
    entry = entries(:expense_one)
    entry.items = [Item.create(:category => categories(:five), :amount => 200)]
    entry.save!
    # "środki z wszystkich dotacji" = saldo 1,5% + salda wszystkich dotacji (fixtures journal_grants)
    sum_one_percent_and_grants = @journal.get_final_balance_one_percent + Grant.all.sum { |grant| @journal.get_final_balance_for_grant(grant) }
    sum = @journal.get_final_balance
    assert_operator sum, :<, 0

    #when
    get journal_path(@journal)

    #then
    expected_message = "Saldo końcowe (#{sum}) jest ujemne - proszę rozliczyć do zera środki z wszystkich dotacji (aktualnie #{sum_one_percent_and_grants})"
    assert_equal expected_message, flash[:alert]
  end

  test "should show journal with sorted by date entries" do
    skip "not implemented"
  end

  test "should show one percent part of an expense entry in the expense sum column" do
    #given
    entry = entries(:expense_one)
    expected_sum = number_with_precision(entry.sum, :precision => 2)
    expected_one_percent = number_with_precision(entry.items.sum { |item| item.amount_one_percent || 0 }, :precision => 2)
    assert_not_equal "0.00", expected_one_percent

    #when
    get journal_path(@journal)

    #then
    assert_response :success
    # the cell of the entry row (not the "Suma" row) - it starts with the entry sum and lists its 1,5% part
    assert_select "td.expense_all", text: /\A#{Regexp.escape(expected_sum)}\s*1,5%:\s*#{Regexp.escape(expected_one_percent)}/
  end

  test "should export one percent part of an expense entry in csv" do
    #given
    entry = entries(:expense_one)
    expected_one_percent = number_with_precision(entry.items.sum { |item| item.amount_one_percent || 0 }, :precision => 2)
    assert_not_equal "0.00", expected_one_percent

    #when
    get journal_path(@journal, :format => :csv)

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

  FIRST_PART = { :from => "2012-01-01", :to => "2012-03-24" }
  SECOND_PART = { :from => "2012-03-25", :to => "2012-12-31" }

  test "journal for a part of the year should show only the entries of that part" do
    #when
    get journal_path(@journal, FIRST_PART)

    #then
    assert_response :success
    assert_equal ["EntryOne", "EntryTwo"], shown_entries

    #when
    get journal_path(@journal, SECOND_PART)

    #then
    assert_equal ["EntryFour"], shown_entries
  end

  test "journal for a part of the year should show the balances and the sums of that part" do
    #when
    get journal_path(@journal, SECOND_PART)

    #then
    assert_select "th", /Saldo początkowe z dnia 2012-03-25:/
    assert_select "th", /Saldo końcowe na dzień 2012-12-31:/
    assert_equal [amount(-103.56), amount(66.44)], shown_balances
    assert_equal [number_with_precision(170, :precision => 2), "-"], shown_sums

    #when
    get journal_path(@journal, FIRST_PART)

    #then
    assert_select "th", /Saldo początkowe z dnia 2012-01-01:/
    assert_select "th", /Saldo końcowe na dzień 2012-03-24:/
    assert_equal [amount(200), amount(-103.56)], shown_balances
    assert_equal ["-", number_with_precision(303.56, :precision => 2)], shown_sums
  end

  test "journal for the whole year should not change" do
    #when
    get journal_path(@journal)

    #then
    assert_equal ["EntryOne", "EntryTwo", "EntryFour"], shown_entries
    assert_equal ["1.", "2.", "3."], shown_numbers
    assert_select "th", /Saldo początkowe:/
    assert_select "th", /Saldo końcowe:/
    assert_equal [amount(200), amount(66.44)], shown_balances
    assert_equal [number_with_precision(170, :precision => 2), number_with_precision(303.56, :precision => 2)], shown_sums
    assert_whole_year
    assert_entries_outside_period nil
    assert_select "a[href=?]", journal_path(@journal, :format => :pdf)
    assert_select "a[href=?]", journal_path(@journal, :format => :csv)
    assert_select "form.report-period[action=?]", journal_path(@journal)
    assert_select "form.report-period input[name=from][value='2012-01-01'][data-min='2012-01-01'][data-max='2012-12-31']"
    assert_select "form.report-period input[name=to][value='2012-12-31']"
  end

  test "period given as the whole year should be just the whole year" do
    #when
    get journal_path(@journal, :from => "2012-01-01", :to => "2012-12-31")

    #then
    assert_response :success
    assert_equal ["EntryOne", "EntryTwo", "EntryFour"], shown_entries
    assert_whole_year
    assert_select "a[href=?]", journal_path(@journal, :format => :pdf)
  end

  test "entries should have the numbers they have in the journal of the whole year" do
    #when
    get journal_path(@journal, SECOND_PART)

    #then
    assert_equal ["3."], shown_numbers
  end

  test "journal for a part of the year should say so and keep the period in the links" do
    #when
    get journal_path(@journal, SECOND_PART)

    #then
    assert_part_of_year "2012-03-25", "2012-12-31"
    assert_select "button#report_period_from", :text => "25 marca"
    assert_select "button#report_period_to", :text => "31 grudnia"
    assert_select "form.report-period a.report-period-whole-year[href=?]", journal_path(@journal, :from => "2012-01-01", :to => "2012-12-31")

    assert_select "a[href=?]", journal_path(@journal, SECOND_PART.merge(:format => :pdf))
    assert_select "a[href=?]", journal_path(@journal, SECOND_PART.merge(:format => :csv))
    assert_select "a[href=?]", new_entry_path(:journal_id => @journal.id, :is_expense => true)
    assert_select "a[href=?]", edit_entry_path(entries(:income_one))
  end

  test "journal for a part of the year should have plain print and csv buttons for that part" do
    [@journal, journals(:bank_2012)].each do |journal|
      get journal_path(journal, SECOND_PART)

      assert_select ".btn-group", 0
      assert_select "a.btn.btn-sm.btn-primary[href=?]", journal_path(journal, SECOND_PART.merge(:format => :pdf)), :text => /Drukuj\z/
      assert_select "a.btn.btn-sm.btn-primary[href=?]", journal_path(journal, SECOND_PART.merge(:format => :csv)), :text => /CSV\z/
    end
  end

  test "journal for a part of the year should say how many entries it does not show" do
    #when
    get journal_path(@journal, SECOND_PART)

    #then
    assert_entries_outside_period "Nie pokazano 2 wpisów spoza tej części roku."

    #when
    get journal_path(@journal, FIRST_PART)

    #then
    assert_entries_outside_period "Nie pokazano 1 wpisu spoza tej części roku."

    #when
    get journal_path(@journal, :from => "2012-01-01", :to => "2012-03-23")

    #then
    assert_empty shown_entries
    assert_entries_outside_period "Nie pokazano 3 wpisów spoza tej części roku."

    #when
    get journal_path(@journal, :from => "2012-03-24", :to => "2012-03-25")

    #then
    assert_equal 3, shown_entries.size
    assert_entries_outside_period nil

    #when
    get journal_path(@journal, SECOND_PART.merge(:format => :csv))

    #then
    assert_no_match(/Nie pokazano/, response.body)
  end

  test "pages of a journal for a part of the year should keep the period" do
    #given
    20.times do
      Entry.create!(:journal => @journal, :date => "2012-02-01", :name => "more", :document_number => "document number", :is_expense => true,
                    :items => [Item.new(:category => categories(:five), :amount => 1)])
    end

    #when
    get journal_path(@journal, FIRST_PART.merge(:items => 20))

    #then
    assert_equal 20, shown_entries.size
    assert_select "a[href*='page=2']"
    assert_select "form.report-period input[type=hidden][name=items][value='20']"
    assert_entries_outside_period "Nie pokazano 1 wpisu spoza tej części roku."

    #when
    get journal_path(@journal, :items => 20, :page => 2)

    #then
    assert_equal ["EntryOne", "EntryTwo"], shown_entries
    assert_equal ["21.", "22."], shown_numbers
    assert_entries_outside_period "Nie pokazano 1 wpisu spoza tej części roku."

    #when
    get journal_path(@journal, SECOND_PART.merge(:items => 20))

    #then
    assert_equal ["EntryFour"], shown_entries
    assert_equal ["23."], shown_numbers
  end

  test "page after the last one should be the last one" do
    #given
    20.times do
      Entry.create!(:journal => @journal, :date => "2012-02-01", :name => "more", :document_number => "document number", :is_expense => true,
                    :items => [Item.new(:category => categories(:five), :amount => 1)])
    end
    get journal_path(@journal, :items => 20, :page => 2)
    assert_equal ["EntryOne", "EntryTwo", "EntryFour"], shown_entries

    #when
    get journal_path(journals(:bank_2012), SECOND_PART)
    get journal_path(@journal, :items => 20, :page => 2)

    #then
    assert_part_of_year "2012-03-25", "2012-12-31"
    assert_equal ["EntryFour"], shown_entries
    assert_equal ["23."], shown_numbers

    #when
    get journal_path(@journal, :items => 20, :page => 7, :from => "2012-01-01", :to => "2012-12-31")

    #then
    assert_response :success
    assert_equal ["EntryOne", "EntryTwo", "EntryFour"], shown_entries
  end

  test "journal csv for a part of the year should have only the entries of that part" do
    #when
    get journal_path(@journal, SECOND_PART.merge(:format => :csv))

    #then
    assert_response :success
    assert_includes response.headers['Content-Disposition'], "za 2012 od 2012-03-25 do 2012-12-31.csv"
    rows = response.body.split("\n").map { |line| line.split("\t") }
    assert_equal ["EntryFour"], rows.drop(1).map { |row| row[rows.first.index("Opis")] }

    #when
    get journal_path(@journal, :format => :csv)

    #then
    assert_includes response.headers['Content-Disposition'], "za 2012.csv"
    rows = response.body.split("\n").map { |line| line.split("\t") }
    assert_equal 3, rows.drop(1).size
  end

  test "should print journal for a part of the year" do
    journal_types(:finance).update!(:name => "Książka finansowa")

    get journal_path(@journal, SECOND_PART.merge(:format => :pdf))

    assert_response :success
    assert_equal "application/pdf", response.media_type
  end

  test "journal printout for a part of the year should say so in its heading" do
    journal_types(:finance).update!(:name => "Książka finansowa")

    with_printouts_as_html do
      #when
      get journal_path(@journal, SECOND_PART.merge(:format => :pdf))

      #then
      assert_select "td b span", :text => "za okres od 2012-03-25 do 2012-12-31"
      assert_select "th", /Saldo początkowe z dnia 2012-03-25:/
      assert_select "th", /Saldo końcowe na dzień 2012-12-31:/
      assert_no_match(/Nie pokazano/, response.body)

      #when
      get journal_path(@journal, :format => :pdf)

      #then
      assert_no_match(/za okres/, response.body)
      assert_select "th", /Saldo początkowe:/
    end
  end

  test "should not show journal for a wrong period" do
    [{ :from => "wczoraj" }, { :from => "2011-12-31", :to => "2012-03-24" }, { :from => "2012-03-25", :to => "2012-03-24" }].each do |period|
      get journal_path(@journal, period)

      assert_redirected_to journal_path(@journal), "period #{period.inspect} should be rejected"
      assert_match "Niepoprawny okres", flash[:wrong_period]
    end

    Item.create!(:entry => entries(:expense_one), :category => categories(:seven), :amount => 1000)
    get journal_path(@journal, :from => "wczoraj")
    follow_redirect!
    assert_select ".alert-danger", /Niepoprawny okres/
    assert_select ".alert-danger", /Saldo końcowe .* jest ujemne/

    get journal_path(@journal, :format => :csv, :from => "2013-01-01")
    assert_response :bad_request

    get journal_path(@journal, :format => :pdf, :from => "2013-01-01")
    assert_response :bad_request
  end

  test "journal opened again should show the remembered part of the year" do
    #given
    get journal_path(@journal, SECOND_PART)

    #when
    get journal_path(@journal)

    #then
    assert_equal ["EntryFour"], shown_entries
    assert_part_of_year "2012-03-25", "2012-12-31"
    assert_select "a[href=?]", journal_path(@journal, SECOND_PART.merge(:format => :pdf))

    #when
    get journal_path(journals(:bank_2012))

    #then
    assert_part_of_year "2012-03-25", "2012-12-31"
  end

  test "journal should show the whole year again after the whole year is chosen" do
    #given
    get journal_path(@journal, SECOND_PART)

    #when
    get journal_path(@journal, :from => "2012-01-01", :to => "2012-12-31")
    get journal_path(@journal)

    #then
    assert_equal ["EntryOne", "EntryTwo", "EntryFour"], shown_entries
    assert_whole_year
  end

  test "part of the year should stay when the unit is chosen and be forgotten with another year" do
    #given
    get journal_path(@journal, SECOND_PART)

    #when
    get journals_url, params: { :unit_id => @journal.unit.id, :journal_type_id => @journal.journal_type.id, :year => @journal.year }

    #then
    assert_redirected_to journal_path(@journal)
    follow_redirect!
    assert_part_of_year "2012-03-25", "2012-12-31"

    #when
    get journals_url, params: { :unit_id => @journal.unit.id, :journal_type_id => @journal.journal_type.id, :year => 2011 }

    #then
    assert_redirected_to journal_path(journals(:finance_2011))
    follow_redirect!
    assert_equal ["EntryThree"], shown_entries
    assert_whole_year

    #when
    get journal_path(@journal)

    #then
    assert_equal ["EntryOne", "EntryTwo", "EntryFour"], shown_entries
    assert_whole_year
  end

  test "journal printout and csv without dates should cover the whole year also when a part is remembered" do
    #given
    journal_types(:finance).update!(:name => "Książka finansowa")
    get journal_path(@journal, SECOND_PART)

    #when
    get journal_path(@journal, :format => :csv)

    #then
    assert_includes response.headers['Content-Disposition'], "za 2012.csv"
    assert_equal 3, response.body.split("\n").drop(1).size

    #when
    get journal_path(@journal, FIRST_PART.merge(:format => :csv))

    #then
    assert_includes response.headers['Content-Disposition'], "za 2012 od 2012-01-01 do 2012-03-24.csv"

    #when
    get journal_path(@journal, :format => :pdf)

    #then
    assert_response :success
    assert_nil assigns(:period)

    #when
    get journal_path(@journal)

    #then
    assert_part_of_year "2012-03-25", "2012-12-31"
  end

  private

  def shown_entries
    css_select("table tbody tr td:nth-child(3) span:first-child").map { |name| name.text.strip }
  end

  def shown_numbers
    css_select("table tbody tr td:first-child > small > span:first-child").map { |number| number.text.strip }
  end

  def shown_balances
    css_select("th#initial-balance").map { |balance| balance.text.strip }.values_at(0, 2)
  end

  def shown_sums
    ["income_all", "expense_all"].map { |column| css_select("tfoot td.#{column} > small").first.children.first.text.strip }
  end

  def amount(value)
    "#{number_with_precision(value, :precision => 2)} zł"
  end
end
