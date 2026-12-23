require 'test_helper'

class EntriesControllerTest < ActionDispatch::IntegrationTest
  include ActionView::Helpers::NumberHelper

  setup do
    sign_in users(:master_1zgm)
    @entry = entries(:expense_one)
    @entry_income = entries(:income_one)
  end

  test "should get new" do
    # get :new, params: {journal_id: @entry.journal_id}
    get new_entry_path, params: {journal_id: @entry.journal_id}
    assert_response :success
  end

  test "should create entry" do
    assert_difference('Entry.count') do

      new_hash = @entry.attributes
      items_hash = Hash.new
      i = 0
      @entry.items.each do |item|
        items_hash[i.to_s] = item.attributes
        items_hash[i.to_s]["id"] = nil
        i += 1
      end
      new_hash["items_attributes"] = items_hash
      new_hash["id"] = nil

      post entries_url, params: {entry: new_hash}
    end

    # po dodaniu wpisu nie wracamy do (wolno ładującej się) książki,
    # tylko pokazujemy stronę potwierdzenia z opcjami kolejnych akcji
    assert_redirected_to entry_path(Entry.last)
    assert_equal 'Wpis dodany', flash[:notice]

    follow_redirect!
    assert_response :success
    assert_select "a[href=?]", new_entry_path(journal_id: @entry.journal_id, is_expense: false), text: /Dodaj nowy wpływ/
    assert_select "a[href=?]", new_entry_path(journal_id: @entry.journal_id, is_expense: true), text: /Dodaj nowy wydatek/
    assert_select "a[href=?]", journal_path(@entry.journal), text: /Wyświetl książkę/
  end

  test "should show all possible categories when editing existing expense entry" do
    get edit_entry_path(@entry)
    assert_select "input.category", Category.where(:year => @entry.journal.year, :is_expense => @entry.is_expense).count * 2
    #przenoszenie kwot miedzy ksiazkami na razie wstrzymane
    #+ Category.where(:year => @entry.journal.year, :is_expense => !@entry.is_expense).count
    Category.where(:year => @entry.journal.year, :is_expense => @entry.is_expense).each do |category|
      assert_select "input.category_id[value='#{category.id}']", true
    end
  end

  test "should show all possible categories when editing existing income entry" do
    get edit_entry_path(@entry_income)
    assert_select "input.category", Category.where(:year => @entry_income.journal.year, :is_expense => @entry_income.is_expense).count
    Category.where(:year => @entry_income.journal.year, :is_expense => @entry_income.is_expense).each do |category|
      assert_select "input.category_id[value='#{category.id}']", true
    end
  end

  test "should not show categories from different years" do
    get edit_entry_path(@entry)
    Category.where('year <> ?', @entry.journal.year).each do |category|
      assert_select "input.category_id[value='#{category.id}']", false
    end
  end

  test "should not show duplicate categories when editing existing expense entry" do
    get edit_entry_path(@entry)
    put entry_url(@entry), params: {entry: {name: "updated"}}
    get edit_entry_path(@entry)
    assert_select "input.category", Category.where(:year => @entry.journal.year, :is_expense => @entry.is_expense).count * 2
    #przenoszenie kwot miedzy ksiazkami na razie wstrzymane
    #+ Category.where(:year => @entry.journal.year, :is_expense => !@entry.is_expense).count
  end

  test "should not show duplicate categories when editing existing income entry" do
    get edit_entry_path(@entry_income)
    put entry_url(@entry_income), params: {entry: {name: "updated"}}
    get edit_entry_path(@entry_income)
    assert_select "input.category", Category.where(:year => @entry_income.journal.year, :is_expense => @entry_income.is_expense).count
  end

  test "should show entry" do
    get entry_path(@entry)
    assert_response :success
  end

  test "should show one percent and grant amounts for expense entry" do
    grant = grants(:one)
    grant.create_income_category_for_year(@entry.journal.year)

    get entry_path(@entry)
    assert_response :success

    assert_select "label", text: "w tym 1,5%"
    assert_select "label", text: "w tym #{grant.name}"

    Category.where(:year => @entry.journal.year, :is_expense => true).each do |category|
      assert_select "label", text: category.name
    end

    # expense_one: dwie pozycje po 30 z 1,5% = 9.99 każda
    one_percent_sum = @entry.items.sum { |item| item.amount_one_percent || 0 }
    assert_select "input#total-sum[value=?]", number_with_precision(@entry.sum, precision: 2)
    assert_select "input#total-sum-one-percent[value=?]", number_with_precision(one_percent_sum, precision: 2)
    assert_select "input#total-sum-grant-#{grant.id}[value=?]", number_with_precision(@entry.get_sum_for_grant(grant), precision: 2)
  end

  test "should not show one percent and grant columns for income entry" do
    grants(:one).create_income_category_for_year(@entry_income.journal.year)

    get entry_path(@entry_income)
    assert_response :success

    assert_select "label", text: /^w tym /, count: 0
    assert_select "input#total-sum-one-percent", count: 0
  end

  test "should get edit" do
    get edit_entry_path(@entry)
    assert_response :success
  end

  test "should edit items when editing entry" do
    get edit_entry_path(@entry)
    assert_select "input.category"
  end

  test "should update entry" do
    put entry_url(@entry), params: {entry: {name: "updated"}}
    assert_redirected_to entry_path(@entry)
    assert_equal 'Zmiany zapisane', flash[:notice]

    follow_redirect!
    assert_response :success
    assert_select "a[href=?]", new_entry_path(journal_id: @entry.journal_id, is_expense: false), text: /Dodaj nowy wpływ/
    assert_select "a[href=?]", new_entry_path(journal_id: @entry.journal_id, is_expense: true), text: /Dodaj nowy wydatek/
    assert_select "a[href=?]", journal_path(@entry.journal), text: /Wyświetl książkę/
  end

  test "should destroy entry" do
    assert_difference('Entry.count', -1) do
      delete entry_path(@entry)
    end

    assert_redirected_to journal_path(@entry.journal)
  end


  test 'should not save empty entry' do
    # given
    entries_count_before = Entry.count
    empty_entry = copy_to_new_hash(@entry)
    reset_amounts(empty_entry)

    # when
    post entries_url, params: {entry: empty_entry}

    #then
    entries_count_after = Entry.count
    assert_equal(entries_count_before, entries_count_after)
  end

  test "should delete items associated with entry" do
    items_count = @entry.items.count
    assert_difference('Item.count', items_count * -1) do
      delete entry_path(@entry)
    end
  end

  PERIOD_WITH_ENTRY = { :from => "2012-01-01", :to => "2012-03-24" }
  PERIOD_WITHOUT_ENTRY = { :from => "2012-03-25", :to => "2012-12-31" }

  test "should warn about a created entry from outside of the remembered part of the year" do
    #given
    get journal_path(@entry.journal, PERIOD_WITHOUT_ENTRY)

    #when
    assert_difference('Entry.count') do
      post entries_url, params: { entry: copy_to_new_hash(@entry) }
    end

    #then
    assert_redirected_to entry_path(Entry.last)
    assert_equal 'Wpis dodany', flash[:notice]
    assert_match "Wpis ma datę 2012-03-24, a książka pokazuje część roku od 25 marca do 31 grudnia", flash[:warning]

    follow_redirect!
    assert_response :success
    assert_equal ["flash_notice", "flash_warning"], css_select(".alert > div").map { |message| message["id"] }
    assert_select ".alert-warning", /po powrocie do książki nie będzie go widać/
    assert_select ".alert-warning a.report-period-whole-year[href=?]", journal_path(@entry.journal, :from => "2012-01-01", :to => "2012-12-31"), text: "Pokaż książkę za cały rok"
    assert_select "a[href=?]", journal_path(@entry.journal), text: /Wyświetl książkę/

    get journal_path(@entry.journal)
    assert_select "form.report-period > a.report-period-whole-year[href=?]", journal_path(@entry.journal, :from => "2012-01-01", :to => "2012-12-31")
  end

  test "should not warn about a created entry from the remembered part of the year" do
    get journal_path(@entry.journal, PERIOD_WITH_ENTRY)

    post entries_url, params: { entry: copy_to_new_hash(@entry) }

    assert_redirected_to entry_path(Entry.last)
    assert_equal 'Wpis dodany', flash[:notice]
    assert_nil flash[:warning]
  end

  test "should not warn about a created entry when the whole year is shown" do
    get journal_path(@entry.journal)

    post entries_url, params: { entry: copy_to_new_hash(@entry) }

    assert_redirected_to entry_path(Entry.last)
    assert_nil flash[:warning]
  end

  test "should warn about an updated entry from outside of the remembered part of the year" do
    #given
    get journal_path(@entry.journal, PERIOD_WITH_ENTRY)

    #when
    put entry_url(@entry), params: { entry: { date: "2012-06-01" } }

    #then
    assert_redirected_to entry_path(@entry)
    assert_equal 'Zmiany zapisane', flash[:notice]
    assert_match "Wpis ma datę 2012-06-01, a książka pokazuje część roku od 1 stycznia do 24 marca", flash[:warning]

    follow_redirect!
    assert_equal ["flash_notice", "flash_warning"], css_select(".alert > div").map { |message| message["id"] }
    assert_select ".alert-warning a.report-period-whole-year[href=?]", journal_path(@entry.journal, :from => "2012-01-01", :to => "2012-12-31"), text: "Pokaż książkę za cały rok"
  end

  test "should not warn about an updated entry from the remembered part of the year" do
    get journal_path(@entry.journal, PERIOD_WITH_ENTRY)

    put entry_url(@entry), params: { entry: { date: "2012-02-01" } }

    assert_redirected_to entry_path(@entry)
    assert_nil flash[:warning]
  end

  test "should not warn about an entry saved outside of the remembered part of the year as json" do
    get journal_path(@entry.journal, PERIOD_WITHOUT_ENTRY)

    post entries_url(:format => :json), params: { entry: copy_to_new_hash(@entry) }
    assert_response :created
    assert_nil flash[:warning]

    put entry_url(@entry, :format => :json), params: { entry: { date: "2012-03-23" } }
    assert_response :success
    assert_nil flash[:warning]

    get journal_path(@entry.journal)
    assert_select ".alert-warning:not(form)", 0
  end

  test "should not warn about an entry of a journal of another year than the remembered part" do
    get journal_path(@entry.journal, PERIOD_WITH_ENTRY)

    put entry_url(entries(:expense_three)), params: { entry: { date: "2011-06-01" } }

    assert_redirected_to entry_path(entries(:expense_three))
    assert_nil flash[:warning]
  end

  def copy_to_new_hash(entry)
    new_hash = entry.attributes
    items_hash = Hash.new
    i = 0
    entry.items.each do |item|
      items_hash[i.to_s] = item.attributes
      items_hash[i.to_s]['id'] = nil
      i += 1
    end
    new_hash['items_attributes'] = items_hash
    new_hash['id'] = nil
    new_hash
  end

  def reset_amounts(entry)
    (0 .. entry['items_attributes'].length - 1).each {|i|
      entry['items_attributes'][i.to_s]['amount'] = 0
    }
  end
end
