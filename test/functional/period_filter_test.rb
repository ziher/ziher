require 'test_helper'

class PeriodFilterTest < ActionDispatch::IntegrationTest
  PART_OF_YEAR = { :from => "2012-03-25", :to => "2012-12-31" }
  WHOLE_YEAR = { :from => "2012-01-01", :to => "2012-12-31" }

  setup do
    sign_in users(:admin)
    @journal = journals(:finance_2012)
    @bank_journal = journals(:bank_2012)
    @unit = units(:troop_1zgm)
    Category.create_income_from_grant_for_year(2012, grants(:one))
  end

  test "pages without a part of the year chosen should show the whole year" do
    filtered_pages.each do |name, path|
      get path

      assert_whole_year
      assert_select "form.report-period[action=?]", path.split("?").first, nil, "#{name} should have the period filter"
    end
  end

  test "pages of lists that only share the year should not have the period filter and should keep the part of the year" do
    get journal_path(@journal, PART_OF_YEAR)

    [units_path, categories_path, grants_path, audits_index_path, units_path(:year => 2012), categories_path(:year => 2012)].each do |path|
      get path

      assert_response :success
      assert_select "form.report-period", 0

      get journal_path(@journal)
      assert_part_of_year "2012-03-25", "2012-12-31"

      get inventory_entries_path
      assert_part_of_year "2012-03-25", "2012-12-31"
    end
  end

  test "part of the year chosen on a journal should be shown by the inventory book, the reports and the bank journal" do
    #when
    get journal_path(@journal, PART_OF_YEAR)

    #then
    assert_part_of_year "2012-03-25", "2012-12-31"

    get inventory_entries_path
    assert_part_of_year "2012-03-25", "2012-12-31"

    get finance_report_path
    assert_part_of_year "2012-03-25", "2012-12-31"
    assert_includes response.body, "Saldo początkowe z dnia 2012-03-25"

    get journal_path(@bank_journal)
    assert_part_of_year "2012-03-25", "2012-12-31"

    filtered_pages.each do |name, path|
      get path
      assert_part_of_year "2012-03-25", "2012-12-31"
    end
  end

  test "part of the year chosen on the inventory book or on a report should be shown by the journals" do
    #when
    get inventory_entries_path(PART_OF_YEAR.merge(:unit_id => @unit.id, :year => 2012))
    get journal_path(@journal)

    #then
    assert_part_of_year "2012-03-25", "2012-12-31"

    #when
    get all_finance_report_path(:year => 2012, :from => "2012-02-01", :to => "2012-02-29")
    get journal_path(@bank_journal)

    #then
    assert_part_of_year "2012-02-01", "2012-02-29"

    get inventory_entries_path
    assert_part_of_year "2012-02-01", "2012-02-29"
  end

  test "whole year chosen on any page should be the whole year on all of them" do
    whole_year = { :journal => journal_path(@journal, WHOLE_YEAR), :inventory => inventory_entries_path(WHOLE_YEAR),
                   :report => finance_report_path(WHOLE_YEAR), :all_units_report => all_finance_report_path(WHOLE_YEAR) }

    whole_year.each do |name, path|
      #given
      get journal_path(@journal, PART_OF_YEAR)

      #when
      get path

      #then
      assert_whole_year

      filtered_pages.each do |page, page_path|
        get page_path
        assert_whole_year
      end
    end
  end

  test "part of the year should be forgotten when the year changes on any page" do
    another_year = { :journal => journal_path(journals(:finance_2011)),
                     :journals_year_list => journals_path(:unit_id => @unit.id, :journal_type_id => @journal.journal_type_id, :year => 2011),
                     :inventory => inventory_entries_path(:year => 2011),
                     :report => finance_report_path(:year => 2011),
                     :all_units_report => all_finance_report_path(:year => 2011),
                     :units => units_path(:year => 2011),
                     :categories => categories_path(:year => 2011) }

    another_year.each do |name, path|
      #given
      get journal_path(@journal, PART_OF_YEAR)
      assert_part_of_year "2012-03-25", "2012-12-31"

      #when
      get path
      follow_redirect! if response.redirect?

      #then
      assert_response :success
      assert_select "form.report-period.alert", 0, "#{name} of 2011 should not be narrowed"

      filtered_pages.each do |page, page_path|
        get page_path
        assert_whole_year
      end
    end
  end

  test "part of the year should not be applied to another year" do
    #given
    get journal_path(@journal, PART_OF_YEAR)

    #when
    get journal_path(journals(:finance_2011))

    #then
    assert_whole_year
    assert_select "table tbody tr td:nth-child(3) span:first-child", :text => "EntryThree"

    #given
    get journal_path(@journal, PART_OF_YEAR)

    #when
    get finance_report_path(:year => 2011)

    #then
    assert_whole_year
    assert_includes response.body, "Saldo początkowe z dnia 2011-01-01"
    assert_includes response.body, "Saldo na dzień 2011-12-31"
  end

  test "printouts and exports without dates should cover the whole year also when a part is remembered" do
    #given
    InventoryEntry.update_all(:remark => "")
    get journal_path(@journal, PART_OF_YEAR)

    #then
    get journal_path(@journal, :format => :csv)
    assert_includes response.headers['Content-Disposition'], "za 2012.csv"

    get inventory_entries_path(:format => :csv, :year => 2012)
    assert_includes response.headers['Content-Disposition'], "za 2012 rok.csv"

    get all_finance_report_path(:format => :csv, :year => 2012)
    assert_includes response.headers['Content-Disposition'], "_za_2012.csv"

    get all_finance_detailed_report_path(:format => :csv, :year => 2012)
    assert_includes response.headers['Content-Disposition'], "_za_2012.csv"

    get finance_report_path(:format => :pdf, :year => 2012, :unit_id => @unit.id)
    assert_response :success
    assert_nil assigns(:period)
  end

  test "printouts and exports with dates should cover these dates and not change the remembered part of the year" do
    #given
    InventoryEntry.update_all(:remark => "")
    get journal_path(@journal, PART_OF_YEAR)
    other_part = { :from => "2012-01-01", :to => "2012-03-24" }

    #then
    get journal_path(@journal, other_part.merge(:format => :csv))
    assert_includes response.headers['Content-Disposition'], "za 2012 od 2012-01-01 do 2012-03-24.csv"

    get inventory_entries_path(other_part.merge(:format => :csv, :year => 2012))
    assert_includes response.headers['Content-Disposition'], "za 2012 rok od 2012-01-01 do 2012-03-24.csv"

    get all_finance_report_path(other_part.merge(:format => :csv, :year => 2012))
    assert_includes response.headers['Content-Disposition'], "_za_2012_od_2012-01-01_do_2012-03-24.csv"

    get journal_path(@journal, WHOLE_YEAR.merge(:format => :csv))
    assert_includes response.headers['Content-Disposition'], "za 2012.csv"

    filtered_pages.each do |name, path|
      get path
      assert_part_of_year "2012-03-25", "2012-12-31"
    end
  end

  test "wrong period should be rejected on every page and forgotten" do
    filtered_pages.each do |name, path|
      #given
      get journal_path(@journal, PART_OF_YEAR)

      #when
      get path, params: { :from => "2012-03-25", :to => "2012-03-24" }

      #then
      assert_redirected_to path, "#{name} should reject the period"
      assert_match "Niepoprawny okres", flash[:wrong_period]

      follow_redirect!
      assert_whole_year
      assert_select ".alert-danger", /Niepoprawny okres .* Pokazano cały rok\./

      get journal_path(@bank_journal)
      assert_whole_year
    end
  end

  test "printouts and exports for a wrong period should be bad requests" do
    wrong = { :year => 2012, :from => "wczoraj" }

    [journal_path(@journal, :format => :csv, :from => "wczoraj"), journal_path(@journal, :format => :pdf, :from => "wczoraj"),
     inventory_entries_path(wrong.merge(:format => :csv)), inventory_entries_path(wrong.merge(:format => :pdf)),
     finance_report_path(wrong.merge(:format => :pdf, :unit_id => @unit.id)), all_finance_report_path(wrong.merge(:format => :csv)),
     all_finance_detailed_report_path(wrong.merge(:format => :csv))].each do |path|
      get path

      assert_response :bad_request, "#{path} should not accept a wrong period"
    end
  end

  private

  def filtered_pages
    { :finance_journal => journal_path(@journal),
      :bank_journal => journal_path(@bank_journal),
      :inventory => inventory_entries_path,
      :unit_report => finance_report_path,
      :unit_one_percent_report => finance_one_percent_report_path,
      :unit_grant_report => finance_grants_report_path,
      :all_units_report => all_finance_report_path,
      :all_units_one_percent_report => all_finance_one_percent_report_path,
      :all_units_grant_report => all_finance_grants_report_path }
  end
end
