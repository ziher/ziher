require 'test_helper'

class InventoryEntriesControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in users(:master_1zgm)
    @inventory_entry = inventory_entries(:one)
  end

  test "should get index" do
    get inventory_entries_path
    assert_response :success
    assert_not_nil assigns(:inventory_entries)
  end

  test "should get new" do
    get new_inventory_entry_path(:unit_id => @inventory_entry.unit_id)
    assert_response :success
  end

  test "should get new without unit in url nor in session" do
    # url opened directly, before visiting /inventory_entries (which puts the unit in the session)
    unit = Unit.find_by_user(users(:master_1zgm)).first
    assert_not_nil unit

    get new_inventory_entry_path(:is_expense => true)

    assert_response :success
    assert_select "input[name='inventory_entry[unit_id]'][value='#{unit.id}']"
    assert_select "select[disabled] option[value='#{unit.id}']", text: unit.full_name
    assert_equal unit.id, session[:current_unit_id]
  end

  test "should get new with unit from session" do
    get inventory_entries_path(:unit_id => @inventory_entry.unit_id)
    assert_response :success

    get new_inventory_entry_path(:is_expense => false)

    assert_response :success
    assert_select "input[name='inventory_entry[unit_id]'][value='#{@inventory_entry.unit_id}']"
  end

  test "should redirect from new to index when user has no units" do
    sign_in users(:master_p_m)
    assert_empty Unit.find_by_user(users(:master_p_m))

    get new_inventory_entry_path(:is_expense => true)

    assert_redirected_to inventory_entries_path
    follow_redirect!
    assert_redirected_to inventory_entries_no_units_path
  end

  test "should render form again with unit when creating inventory_entry fails validation without unit in session" do
    assert_no_difference('InventoryEntry.count') do
      post inventory_entries_url, params: {inventory_entry: @inventory_entry.attributes.merge("name" => "")}
    end

    assert_response :success
    assert_select "input[name='inventory_entry[unit_id]'][value='#{@inventory_entry.unit_id}']"
  end

  test "should create inventory_entry" do
    assert_difference('InventoryEntry.count') do
      post inventory_entries_url, params: {inventory_entry: @inventory_entry.attributes}
    end

    assert_redirected_to inventory_entry_path(assigns(:inventory_entry))
  end

  test "should show inventory_entry" do
    get inventory_entry_path(@inventory_entry)
    assert_response :success
  end

  test "should get edit" do
    get edit_inventory_entry_path(@inventory_entry)
    assert_response :success
  end

  test "should update inventory_entry" do
    put inventory_entry_url(@inventory_entry), params: {inventory_entry: {name: "updated"}}
    assert_redirected_to inventory_entry_path(assigns(:inventory_entry))
  end

  test "should destroy inventory_entry" do
    assert_difference('InventoryEntry.count', -1) do
      delete inventory_entry_path(@inventory_entry)
    end

    assert_redirected_to inventory_entries_path
  end

  PART_OF_YEAR = { :from => "2012-03-01", :to => "2012-10-31" }

  test "index for the whole year should show all entries of the year" do
    #given
    create_entries_of_2012

    #when
    get inventory_entries_path(:year => 2012)

    #then
    assert_whole_year
    assert_equal ["MyString", "MyString", "March", "November"], shown_names
    assert_equal ["1.", "2.", "3.", "4."], shown_numbers
    assert_equal "71,98", shown_total
    assert_select "form.report-period[action=?]", inventory_entries_path
    assert_select "form.report-period input[type=hidden][name=year][value='2012']"
    assert_select "form.report-period input[type=hidden][name=unit_id][value=?]", @inventory_entry.unit_id.to_s
    assert_export_menu "Drukuj", [["Drukuj rok 2012", inventory_entries_path(:format => :pdf, :year => 2012)],
                                  ["Drukuj wszystkie lata", inventory_entries_path(:format => :pdf, :year => "0")]]
    assert_export_menu "CSV", [["CSV rok 2012", inventory_entries_path(:format => :csv, :year => 2012)],
                               ["CSV wszystkie lata", inventory_entries_path(:format => :csv, :year => "0")]]
    assert_entries_outside_period nil
  end

  test "index for a part of the year should show only the entries of that part" do
    #given
    create_entries_of_2012

    #when
    get inventory_entries_path(PART_OF_YEAR.merge(:year => 2012))

    #then
    assert_part_of_year "2012-03-01", "2012-10-31"
    assert_equal ["March"], shown_names
    assert_equal ["3."], shown_numbers
    assert_equal "20,00", shown_total
    assert_export_menu "Drukuj", [["Drukuj część roku: 1 marca – 31 października 2012", inventory_entries_path(PART_OF_YEAR.merge(:format => :pdf, :year => 2012))],
                                  ["Drukuj cały rok 2012", inventory_entries_path(:format => :pdf, :year => 2012)],
                                  ["Drukuj wszystkie lata", inventory_entries_path(:format => :pdf, :year => "0")]]
    assert_export_menu "CSV", [["CSV część roku: 1 marca – 31 października 2012", inventory_entries_path(PART_OF_YEAR.merge(:format => :csv, :year => 2012))],
                               ["CSV cały rok 2012", inventory_entries_path(:format => :csv, :year => 2012)],
                               ["CSV wszystkie lata", inventory_entries_path(:format => :csv, :year => "0")]]
    assert_entries_outside_period "Nie pokazano 3 wpisów spoza tej części roku."

    #when
    get inventory_entries_path

    #then
    assert_part_of_year "2012-03-01", "2012-10-31"
    assert_equal ["March"], shown_names
  end

  test "index should show the whole year again after the whole year is chosen or the year changes" do
    #given
    create_entries_of_2012
    get inventory_entries_path(PART_OF_YEAR.merge(:year => 2012))

    #when
    get inventory_entries_path(:year => 2012, :from => "2012-01-01", :to => "2012-12-31")
    get inventory_entries_path

    #then
    assert_whole_year
    assert_equal 4, shown_names.size

    #given
    get inventory_entries_path(PART_OF_YEAR.merge(:year => 2012))

    #when
    get inventory_entries_path(:year => 2011)

    #then
    assert_whole_year
    assert_empty shown_names

    #when
    get inventory_entries_path(:year => 2012)

    #then
    assert_whole_year
    assert_equal 4, shown_names.size
  end

  test "index for a part of the year should say how many entries of the year it does not show" do
    #given
    create_entries_of_2012

    #when
    get inventory_entries_path(:year => 2012, :from => "2012-01-01", :to => "2012-10-31")

    #then
    assert_entries_outside_period "Nie pokazano 1 wpisu spoza tej części roku."

    #when
    get inventory_entries_path(:year => 2012, :from => "2012-02-09", :to => "2012-11-01")

    #then
    assert_entries_outside_period nil

    #when
    get inventory_entries_path(:format => :csv, :year => 2012, :from => "2012-01-01", :to => "2012-10-31")

    #then
    assert_no_match(/Nie pokazano/, response.body)
  end

  test "pages of the index for a part of the year should keep the numbers of the whole year" do
    #given
    create_entries_of_2012
    21.times { InventoryEntry.create!(@inventory_entry.attributes.except("id").merge("name" => "April", "date" => "2012-04-01", "remark" => "")) }

    #when
    get inventory_entries_path(PART_OF_YEAR.merge(:year => 2012, :items => 20))

    #then
    assert_equal 20, shown_names.size
    assert_equal "3.", shown_numbers.first
    assert_equal "22.", shown_numbers.last
    assert_select "form.report-period input[type=hidden][name=items][value='20']"
    assert_entries_outside_period "Nie pokazano 3 wpisów spoza tej części roku."

    #when
    get inventory_entries_path(:items => 20, :page => 2)

    #then
    assert_equal ["April", "April"], shown_names
    assert_equal ["23.", "24."], shown_numbers
    assert_entries_outside_period "Nie pokazano 3 wpisów spoza tej części roku."
  end

  test "page after the last one should be the last one" do
    #given
    create_entries_of_2012
    21.times { InventoryEntry.create!(@inventory_entry.attributes.except("id").merge("name" => "April", "date" => "2012-04-01", "remark" => "")) }
    get inventory_entries_path(:year => 2012, :items => 20, :page => 2)
    assert_equal 5, shown_names.size

    #when
    get inventory_entries_path(:year => 2012, :from => "2012-01-01", :to => "2012-03-01")
    get inventory_entries_path(:items => 20, :page => 2)

    #then
    assert_part_of_year "2012-01-01", "2012-03-01"
    assert_equal ["MyString", "MyString", "March"], shown_names
    assert_equal ["1.", "2.", "3."], shown_numbers
  end

  test "csv for a part of the year should have only the entries of that part" do
    #given
    create_entries_of_2012

    #when
    get inventory_entries_path(PART_OF_YEAR.merge(:format => :csv, :year => 2012))

    #then
    assert_response :success
    assert_includes response.headers['Content-Disposition'], "ksiazka inwentarzowa za 2012 rok od 2012-03-01 do 2012-10-31.csv"
    assert_equal ["March"], csv_names
  end

  test "printout and csv without dates should cover the whole year also when a part is remembered" do
    #given
    create_entries_of_2012
    get inventory_entries_path(PART_OF_YEAR.merge(:year => 2012))

    #when
    get inventory_entries_path(:format => :csv, :year => 2012)

    #then
    assert_includes response.headers['Content-Disposition'], "ksiazka inwentarzowa za 2012 rok.csv"
    assert_equal 4, csv_names.size

    #when
    get inventory_entries_path(:format => :pdf, :year => 2012)

    #then
    assert_response :success
    assert_equal "application/pdf", response.media_type
    assert_nil assigns(:period)
    assert_equal 4, assigns(:inventory_entries).size

    #when
    get inventory_entries_path

    #then
    assert_part_of_year "2012-03-01", "2012-10-31"
  end

  test "should print index for a part of the year" do
    #given
    create_entries_of_2012

    #when
    get inventory_entries_path(PART_OF_YEAR.merge(:format => :pdf, :year => 2012))

    #then
    assert_response :success
    assert_equal "application/pdf", response.media_type
    assert_equal ["March"], assigns(:inventory_entries).map(&:name)
    assert_equal Date.new(2012, 3, 1)..Date.new(2012, 10, 31), assigns(:period)
  end

  test "printout for a part of the year should say so in its heading" do
    #given
    create_entries_of_2012

    with_printouts_as_html do
      #when
      get inventory_entries_path(PART_OF_YEAR.merge(:format => :pdf, :year => 2012))

      #then
      assert_select "td b span", :text => "za okres od 2012-03-01 do 2012-10-31"
      assert_equal ["March"], shown_names
      assert_equal ["3."], shown_numbers
      assert_no_match(/Nie pokazano/, response.body)

      #when
      get inventory_entries_path(:format => :pdf, :year => 2012)

      #then
      assert_no_match(/za okres/, response.body)
      assert_equal 4, shown_names.size

      #when
      get inventory_entries_path(PART_OF_YEAR.merge(:format => :pdf, :year => 0))

      #then
      assert_no_match(/za okres/, response.body)
      assert_equal 4, shown_names.size
    end
  end

  test "printout and csv of all years should not change with a part of the year" do
    #given
    create_entries_of_2012
    InventoryEntry.create!(@inventory_entry.attributes.except("id").merge("name" => "Last year", "date" => "2011-05-05", "remark" => ""))
    get inventory_entries_path(PART_OF_YEAR.merge(:year => 2012))

    #when
    get inventory_entries_path(PART_OF_YEAR.merge(:format => :csv, :year => 0))

    #then
    assert_response :success
    assert_equal ["Last year", "MyString", "MyString", "March", "November"], csv_names
    assert_no_match(/ od /, response.headers['Content-Disposition'])

    #when
    get inventory_entries_path(:format => :pdf, :year => 0)

    #then
    assert_response :success
    assert_equal 5, assigns(:inventory_entries).size
    assert_nil assigns(:period)
  end

  test "printout and csv of all years should not change the selected year nor the remembered part of the year" do
    #given
    create_entries_of_2012
    get inventory_entries_path(PART_OF_YEAR.merge(:year => 2012))

    #when
    get inventory_entries_path(:format => :csv, :year => 0)
    get inventory_entries_path(:format => :pdf, :year => 0)

    #then
    assert_equal 2012, session[:current_year]

    get inventory_entries_path
    assert_part_of_year "2012-03-01", "2012-10-31"
    assert_equal ["March"], shown_names
    assert_select "select option[selected][value='2012']"

    #given
    get inventory_entries_path(:year => 2012, :from => "2012-01-01", :to => "2012-12-31")

    #when
    get inventory_entries_path(:format => :csv, :year => 0)

    #then
    assert_includes response.headers['Content-Disposition'], "ksiazka inwentarzowa za lata 2011-#{Time.now.year}.csv"

    get inventory_entries_path
    assert_whole_year
    assert_equal 4, shown_names.size
  end

  test "index asked for all years should show the selected year and the remembered part of it" do
    #given
    create_entries_of_2012
    get inventory_entries_path(PART_OF_YEAR.merge(:year => 2012))

    #when
    get inventory_entries_path(:year => 0)

    #then
    assert_equal 2012, session[:current_year]
    assert_part_of_year "2012-03-01", "2012-10-31"
    assert_equal ["March"], shown_names
    assert_select "select option[selected][value='2012']"
    assert_select "form.report-period input[type=hidden][name=year][value='2012']"
    assert_select "a[href=?]", inventory_entries_path(PART_OF_YEAR.merge(:format => :pdf, :year => 2012)), :text => "Drukuj część roku: 1 marca – 31 października 2012"

    #given
    get inventory_entries_path(:year => 2012, :from => "2012-01-01", :to => "2012-12-31")

    #when
    get inventory_entries_path(:year => 0)

    #then
    assert_equal 2012, session[:current_year]
    assert_whole_year
    assert_equal 4, shown_names.size
    assert_select "a[href=?]", inventory_entries_path(:format => :pdf, :year => 2012), :text => "Drukuj rok 2012"
  end

  test "should not show index for a wrong period" do
    [{ :from => "wczoraj" }, { :from => "2011-12-31", :to => "2012-03-24" }, { :from => "2012-03-25", :to => "2012-03-24" }].each do |period|
      get inventory_entries_path(period.merge(:year => 2012))

      assert_redirected_to inventory_entries_path(:year => 2012), "period #{period.inspect} should be rejected"
      assert_match "Niepoprawny okres", flash[:wrong_period]
    end

    follow_redirect!
    assert_whole_year
    assert_select ".alert-danger", /Niepoprawny okres/

    get inventory_entries_path(:format => :csv, :year => 2012, :from => "2013-01-01")
    assert_response :bad_request

    get inventory_entries_path(:format => :pdf, :year => 2012, :from => "2013-01-01")
    assert_response :bad_request
  end

  test "should warn about a created inventory_entry from outside of the remembered part of the year" do
    #given
    get inventory_entries_path(PART_OF_YEAR.merge(:year => 2012))

    #when
    post inventory_entries_url, params: { inventory_entry: @inventory_entry.attributes }

    #then
    assert_redirected_to inventory_entry_path(assigns(:inventory_entry))
    assert_equal 'Wpis utworzony.', flash[:notice]
    assert_match "Wpis ma datę 2012-02-09, a książka pokazuje część roku od 1 marca do 31 października", flash[:warning]

    follow_redirect!
    assert_equal ["flash_notice", "flash_warning"], css_select(".alert > div").map { |message| message["id"] }
    whole_year = inventory_entries_path(:unit_id => @inventory_entry.unit_id, :year => 2012, :from => "2012-01-01", :to => "2012-12-31")
    assert_select ".alert-warning a.report-period-whole-year[href=?]", whole_year, text: "Pokaż książkę za cały rok"

    get inventory_entries_path
    assert_select "form.report-period > a.report-period-whole-year[href=?]", whole_year
  end

  test "should warn about an updated inventory_entry from outside of the remembered part of the year" do
    #given
    get inventory_entries_path(:year => 2012, :from => "2012-01-01", :to => "2012-02-09")

    #when
    put inventory_entry_url(@inventory_entry), params: { inventory_entry: { date: "2012-02-10" } }

    #then
    assert_redirected_to inventory_entry_path(@inventory_entry)
    assert_equal 'Zmiany zapisane.', flash[:notice]
    assert_match "Wpis ma datę 2012-02-10, a książka pokazuje część roku od 1 stycznia do 9 lutego", flash[:warning]

    follow_redirect!
    assert_equal ["flash_notice", "flash_warning"], css_select(".alert > div").map { |message| message["id"] }
    assert_select ".alert-warning a.report-period-whole-year[href=?]",
                  inventory_entries_path(:unit_id => @inventory_entry.unit_id, :year => 2012, :from => "2012-01-01", :to => "2012-12-31"), text: "Pokaż książkę za cały rok"
  end

  test "should not warn about an inventory_entry from the remembered part of the year, from another year or without a part remembered" do
    post inventory_entries_url, params: { inventory_entry: @inventory_entry.attributes }
    assert_nil flash[:warning]

    get inventory_entries_path(PART_OF_YEAR.merge(:year => 2012))

    post inventory_entries_url, params: { inventory_entry: @inventory_entry.attributes.merge("date" => "2012-03-01") }
    assert_nil flash[:warning]

    put inventory_entry_url(@inventory_entry), params: { inventory_entry: { date: "2011-02-09" } }
    assert_redirected_to inventory_entry_path(@inventory_entry)
    assert_nil flash[:warning]

    post inventory_entries_url(:format => :json), params: { inventory_entry: @inventory_entry.attributes }
    assert_response :created
    assert_nil flash[:warning]

    put inventory_entry_url(inventory_entries(:two), :format => :json), params: { inventory_entry: { date: "2012-02-10" } }
    assert_response :success
    assert_nil flash[:warning]
  end

  private

  def create_entries_of_2012
    { "March" => ["2012-03-01", 20], "November" => ["2012-11-01", 32] }.each do |name, (date, value)|
      InventoryEntry.create!(@inventory_entry.attributes.except("id").merge("name" => name, "date" => date, "total_value" => value))
    end
    InventoryEntry.update_all(:remark => "")
  end

  def shown_names
    css_select("table tr td:nth-child(4)").map { |name| name.text.strip }
  end

  def shown_numbers
    css_select("table tr td:first-child").map { |number| number.text.strip }.grep(/\A\d+\.\z/)
  end

  def shown_total
    css_select("table tr").find { |row| row.text.include?("Razem") }.css("td")[1].text.strip
  end

  def csv_names
    rows = response.body.split("\n").map { |line| line.split("\t") }
    rows.drop(1).map { |row| row[rows.first.index("Nazwa")] }
  end
end
