class ReportsController < ApplicationController

  INITIAL_BALANCE_KEY = "initial_balance"
  TOTAL_BALANCE_INCOME_KEY = "total_balance_income"
  TOTAL_BALANCE_EXPENSE_KEY = "total_balance_expense"

  REPORT_DATE_FORMAT = "%Y-%m-%d"
  REPORT_DATE_PATTERN = /\A\d{4}-\d{2}-\d{2}\z/
  REPORT_YEAR_PATTERN = /\A\d{4}\z/

  helper ReportsHelper

  # the authorization comes first, so that a user who must not see the report gets the same answer
  # no matter what period was asked for
  before_action :authorize_unit_report, :only => [:finance, :finance_one_percent, :finance_grants]
  before_action :authorize_all_units_report, :only => [:all_finance, :all_finance_one_percent, :all_finance_grants, :all_finance_detailed]
  before_action :set_report_period

  def finance
    @report_header = 'Raporty > Sprawozdanie finansowe'
    @report_link = finance_report_path

    set_report_global_variables(@selected_unit_id)

    create_hashes_for(:amount,
                      :initial_balance,
                      nil,
                      @selected_unit_id)

    respond_to do |format|
      format.html {# finance.html.erb
        @pdf_report_link = finance_report_path(report_link_params(:pdf))
      }
      format.pdf {
        @generation_time = Time.now
        render pdf: 'sprawozdanie_finansowe_' + get_time_postfix, template: 'reports/finance'
      }
    end
  end

  def finance_one_percent
    @report_header = 'Raporty > Sprawozdanie finansowe dla dotacji 1,5%'
    @report_link = finance_one_percent_report_path

    set_report_global_variables(@selected_unit_id)

    create_hashes_for(:amount_one_percent,
                      :initial_balance_one_percent,
                      nil,
                      @selected_unit_id)

    respond_to do |format|
      format.html {
        @pdf_report_link = finance_one_percent_report_path(report_link_params(:pdf))
        render 'finance'
      }
      format.pdf {
        @generation_time = Time.now
        @report_short_name = "dotacji 1,5% podatku dochodowego od osób fizycznych"
        @report_long_name = @report_short_name
        render pdf: 'sprawozdanie_finansowe_1procent_' + get_time_postfix, template: 'reports/one_percent'
      }
    end
  end

  def finance_grants
    set_report_global_variables(@selected_unit_id)

    grant = get_grant

    @report_header = 'Raporty > Sprawozdanie finansowe dla dotacji ' + grant.name
    @report_link = finance_grants_report_path

    create_hashes_for(:amount,
                      :initial_grant_balance,
                      grant.id,
                      @selected_unit_id)

    respond_to do |format|
      format.html {
        @pdf_report_link = finance_grants_report_path(report_link_params(:pdf))
        render 'finance'
      }
      format.pdf {
        @generation_time = Time.now
        @report_short_name = "dotacji #{grant.name}"
        @report_long_name = "dotacji \"#{grant.description}\""
        render pdf: 'sprawozdanie_finansowe_dotacja_' + get_time_postfix, template: 'reports/one_percent'
      }
    end
  end


  def all_finance
    @report_header = 'Raporty > Całościowe sprawozdanie finansowe'
    @report_link = all_finance_report_path

    set_report_global_variables

    create_hashes_for(:amount, :initial_balance)

    @open_old_journals = Journal.find_old_open(@selected_year)
    @open_current_journals = Journal.find_open_by_year(@selected_year)

    respond_to do |format|
      format.html {
        @pdf_report_link = all_finance_report_path(report_link_params(:pdf))
        @csv_report_link = all_finance_report_path(report_link_params(:csv))
        @csv_entries_report_link = all_finance_detailed_report_path(report_link_params(:csv))
        render 'all_finance'
      }
      format.pdf {
        @generation_time = Time.now
        render pdf: 'calosciowe_sprawozdanie_finansowe_' + get_time_postfix, template: 'reports/all_finance'
      }
      format.csv {

        @all_finance_hashes = Hash.new
        @all_bank_hashes = Hash.new
        @total_hashes = Hash.new

        @user_units = Unit.find_by_user(current_user)
        @user_units.each do |unit|
          create_hashes_for(:amount, :initial_balance, nil, unit.id)
          @all_finance_hashes[unit.id] = @finance_hash
          @all_bank_hashes[unit.id] = @bank_hash
          @total_hashes[unit.id] = @total_hash
        end

        response.headers['Content-Type'] = 'text/csv"'
        response.headers['Content-Disposition'] = "attachment; filename=\"ziher_calosciowe_sprawozdanie_finansowe_za_#{session[:current_year]}#{period_filename_suffix}.csv\""

        render template: 'reports/all_finance'
      }
    end
  end

  def all_finance_one_percent
    @report_header = 'Raporty > Całościowe sprawozdanie finansowe dla dotacji 1,5%'
    @report_link = all_finance_one_percent_report_path

    set_report_global_variables

    create_hashes_for(:amount_one_percent, :initial_balance_one_percent)

    @open_old_journals = Journal.find_old_open(@selected_year)
    @open_current_journals = Journal.find_open_by_year(@selected_year)

    respond_to do |format|
      format.html {
        @pdf_report_link = all_finance_one_percent_report_path(report_link_params(:pdf))
        @csv_report_link = all_finance_one_percent_report_path(report_link_params(:csv))
        @csv_entries_report_link = all_finance_detailed_report_path(report_link_params(:csv))
        render 'all_finance'
      }
      format.pdf {
        @generation_time = Time.now
        @report_short_name = "dotacji 1,5% podatku dochodowego od osób fizycznych"
        @report_long_name = @report_short_name
        render pdf: 'calosciowe_sprawozdanie_finansowe_1procent_' + get_time_postfix, template: 'reports/all_one_percent'
      }
      format.csv {
        @all_finance_hashes = Hash.new
        @all_bank_hashes = Hash.new
        @total_hashes = Hash.new

        @user_units = Unit.find_by_user(current_user)
        @user_units.each do |unit|
          create_hashes_for(:amount_one_percent, :initial_balance_one_percent, nil, unit.id)
          @all_finance_hashes[unit.id] = @finance_hash
          @all_bank_hashes[unit.id] = @bank_hash
          @total_hashes[unit.id] = @total_hash
        end

        response.headers['Content-Type'] = 'text/csv"'
        response.headers['Content-Disposition'] = "attachment; filename=\"ziher_calosciowe_sprawozdanie_finansowe_1_procent_za_#{session[:current_year]}#{period_filename_suffix}.csv\""

        render template: 'reports/all_finance'
      }
    end

  end

  def all_finance_grants
    set_report_global_variables

    grant = get_grant

    @report_header = 'Raporty > Całościowe sprawozdanie finansowe dla dotacji ' + grant.name
    @report_link = all_finance_grants_report_path

    create_hashes_for(:amount, :initial_grant_balance, grant.id)

    @open_old_journals = Journal.find_old_open(@selected_year)
    @open_current_journals = Journal.find_open_by_year(@selected_year)

    respond_to do |format|
      format.html {
        @pdf_report_link = all_finance_grants_report_path(report_link_params(:pdf))
        @csv_report_link = all_finance_grants_report_path(report_link_params(:csv))
        @csv_entries_report_link = all_finance_detailed_report_path(report_link_params(:csv))
        render 'all_finance'
      }
      format.pdf {
        @generation_time = Time.now
        @report_short_name = "dotacji #{grant.name}"
        @report_long_name = "dotacji \"#{grant.description}\""
        render pdf: 'calosciowe_sprawozdanie_finansowe_dotacja_' + get_time_postfix, template: 'reports/all_one_percent'
      }
      format.csv {
        @all_finance_hashes = Hash.new
        @all_bank_hashes = Hash.new
        @total_hashes = Hash.new

        @user_units = Unit.find_by_user(current_user)
        @user_units.each do |unit|
          create_hashes_for(:amount, :initial_grant_balance, grant.id, unit.id)
          @all_finance_hashes[unit.id] = @finance_hash
          @all_bank_hashes[unit.id] = @bank_hash
          @total_hashes[unit.id] = @total_hash
        end

        response.headers['Content-Type'] = 'text/csv"'
        response.headers['Content-Disposition'] = "attachment; filename=\"ziher_calosciowe_sprawozdanie_finansowe_dotacja_za_#{session[:current_year]}#{period_filename_suffix}.csv\""

        render template: 'reports/all_finance'
      }
    end

  end

  def all_finance_detailed
    @selected_year = params[:year] || session[:current_year]
    @categories_expense = Category.find_by_year_and_type(@selected_year, true)
    @categories_income = Category.find_by_year_and_type(@selected_year, false)

    @journals = Journal.includes(:entries => :items).where(:year => @selected_year)

    @all_journals_entries = Array.new()

    @journals.each do |journal|
      @all_journals_entries.append(journal.entries.order('date', 'id'))
    end

    respond_to do |format|
      format.csv {
        response.headers['Content-Type'] = 'text/csv"'
        response.headers['Content-Disposition'] = "attachment; filename=\"ziher_calosciowe_szczegolowe_sprawozdanie_finansowe_za_#{@selected_year}#{period_filename_suffix}.csv\""

        render template: 'reports/all_finance_detailed'
      }
    end
  end

  private

  # Reports of a unit are for the users who can view the entries of the selected unit
  def authorize_unit_report
    @user_units = Unit.find_by_user(current_user)

    @selected_unit_id = params[:unit_id] || session[:current_unit_id]

    unless current_user.is_superadmin || current_user.can_view_unit_entries(Unit.find(@selected_unit_id))
      redirect_to root_path, alert: I18n.t(:default, :scope => :unauthorized)
      return
    end

    session[:current_unit_id] = @selected_unit_id.to_i
  end

  # Reports of all units are for superadmin only
  def authorize_all_units_report
    unless current_user.is_superadmin
      redirect_to root_path, alert: I18n.t(:default, :scope => :unauthorized)
    end
  end

  # Reads the optional period of the report from params[:from] and params[:to]. Without them the
  # report covers the whole selected year, exactly as it did before the periods were introduced.
  # The period has to fit in the selected year, because the journals and the categories are yearly.
  #
  # Sets:
  #  @report_period - range of dates, nil for the whole year
  #  @period_params - params to add to the links to keep the period, empty for the whole year
  def set_report_period
    @report_period = nil
    @period_params = {}

    year = report_period_year
    @period_min = year.nil? ? nil : Date.new(year, 1, 1)
    @period_max = year.nil? ? nil : Date.new(year, 12, 31)

    from_param = params[:from]
    to_param = params[:to]

    # a report opened without a period shows the period chosen before, see remembered_report_period
    from_param, to_param = remembered_report_period(year) if from_param.blank? && to_param.blank?
    return if from_param.blank? && to_param.blank?

    # without a proper year there is nothing to check the period against
    if year.nil?
      reject_report_period
      return
    end

    from = from_param.blank? ? @period_min : parse_report_date(from_param)
    to = to_param.blank? ? @period_max : parse_report_date(to_param)

    if from.nil? || to.nil? || from.year != year || to.year != year || from > to
      reject_report_period
      return
    end

    # the whole year given explicitly is still just the whole year - this is how it is chosen in
    # the period selector (from 1 January to 31 December)
    if from == @period_min && to == @period_max
      session.delete(:report_period) if request.format.html?
      return
    end

    @report_period = from..to
    @period_params = { :year => year, :from => from.strftime(REPORT_DATE_FORMAT), :to => to.strftime(REPORT_DATE_FORMAT) }

    session[:report_period] = @period_params.stringify_keys if request.format.html?
  end

  # The period chosen on a report page is remembered, so that it stays when another report is opened
  # from the menu - until the whole year is chosen or the selected year changes.
  # Only pages use it. Printouts and exports do not: their links say what period they are for, and
  # a link without a period has to give the whole year also when a period was chosen in another
  # browser tab in the meantime.
  #
  # Returns the remembered dates (as given in the params), nothing when there is no period to use.
  def remembered_report_period(year)
    remembered = session[:report_period]
    return nil if remembered.nil? || !request.format.html?

    if remembered["year"] != year
      session.delete(:report_period)
      return nil
    end

    [remembered["from"], remembered["to"]]
  end

  # Selected year as a number, nil when it is not a year - the same value the reports use as the
  # selected year, but checked, because the period is validated against it
  def report_period_year
    year = (params[:year] || session[:current_year]).to_s
    return nil unless REPORT_YEAR_PATTERN.match?(year) && year.to_i > 0

    year.to_i
  end

  # Date.strptime alone is not enough: it ignores whatever follows the date ("2026-10-311" is
  # 2026-10-31 for it) and accepts dates without the leading zeros
  def parse_report_date(value)
    return nil unless value.is_a?(String) && REPORT_DATE_PATTERN.match?(value)

    Date.strptime(value, REPORT_DATE_FORMAT)
  rescue ArgumentError
    nil
  end

  # A report silently falling back to the whole year would show wrong numbers for the requested
  # period, so a wrong period is never ignored.
  def reject_report_period
    if request.format.html?
      session.delete(:report_period)
      kept_params = params.permit(:year, :unit_id, :grant_id).to_h.symbolize_keys.compact_blank
      redirect_to url_for(kept_params.merge(:only_path => true)), alert: 'Niepoprawny okres sprawozdania - daty należy podać w formacie RRRR-MM-DD, obie muszą być z wybranego roku, a data początkowa nie może być późniejsza niż końcowa.'
    else
      head :bad_request
    end
  end

  # Params of a link to another format of the displayed report. A link to a report for a period
  # carries everything that selects the report (the period with its year, the unit and the grant),
  # because the unit and the grant remembered in the session could have been changed in another
  # browser tab in the meantime. Links of the whole year reports stay as they were.
  def report_link_params(format)
    link_params = @period_params.dup

    unless link_params.empty?
      link_params[:unit_id] = @selected_unit_id unless @selected_unit_id.blank?
      link_params[:grant_id] = @selected_grant_id unless @selected_grant_id.blank?
    end

    link_params.merge(:format => format)
  end

  def period_filename_suffix
    return "" if @report_period.nil?

    "_od_#{@period_params[:from]}_do_#{@period_params[:to]}"
  end

  def set_report_global_variables(unit_id = nil)
    @selected_year = params[:year] || session[:current_year]
    @report_start_date = get_report_start_date(@selected_year)
    @report_end_date = get_report_end_date(@selected_year)
    session[:current_year] = @selected_year

    if unit_id != nil
      @user_units.each do |unit|
        if unit.id.to_s == @selected_unit_id.to_s
          @selected_unit_name = unit.full_name
        end
      end
    end

    @grants = Grant.get_by_year(@selected_year)
  end

  def create_hashes_for(amount_type, initial_balance_type, grant_id = nil, unit_id = nil)

    @years = Journal.find_all_years
    @categories = Category.where(:year => @selected_year)

    @initial_balance_key = INITIAL_BALANCE_KEY
    @total_balance_income_key = TOTAL_BALANCE_INCOME_KEY
    @total_balance_expense_key = TOTAL_BALANCE_EXPENSE_KEY


    @finance_hash = create_hash_for_amount_type(JournalType::FINANCE_TYPE_ID,
                                                @selected_year,
                                                amount_type,
                                                initial_balance_type,
                                                grant_id,
                                                unit_id)

    @bank_hash = create_hash_for_amount_type(JournalType::BANK_TYPE_ID,
                                             @selected_year,
                                             amount_type,
                                             initial_balance_type,
                                             grant_id,
                                             unit_id)

    @total_hash = get_totals(@finance_hash, @bank_hash)
  end

  def create_hash_for_amount_type(journal_type, year, amount_type, initial_balance_type, grant_id = nil, unit_id = nil)
    hash = get_categories_hash(journal_type, year, amount_type, grant_id, unit_id)

    hash.merge!(get_initial_balances(journal_type, year, initial_balance_type, grant_id, unit_id))
    hash[INITIAL_BALANCE_KEY] += get_balance_change_before_period(journal_type, year, amount_type, grant_id, unit_id)

    hash.merge!(get_total_balances(hash, year))

    return hash
  end

  def get_totals(finance_hash, bank_hash)
    hash = Hash.new

    income = finance_hash[TOTAL_BALANCE_INCOME_KEY] + bank_hash[TOTAL_BALANCE_INCOME_KEY]
    expense = finance_hash[TOTAL_BALANCE_EXPENSE_KEY] + bank_hash[TOTAL_BALANCE_EXPENSE_KEY]

    hash[:income] = income
    hash[:expense] = expense

    finance_sum = finance_hash[TOTAL_BALANCE_INCOME_KEY] - finance_hash[TOTAL_BALANCE_EXPENSE_KEY]
    bank_sum = bank_hash[TOTAL_BALANCE_INCOME_KEY] - bank_hash[TOTAL_BALANCE_EXPENSE_KEY]

    hash[:finance_sum] = finance_sum
    hash[:bank_sum] = bank_sum

    sum = income - expense

    hash[:sum] = sum

    return hash
  end

  def get_total_balances(account_hash, year)
    hash = Hash.new

    categories = Category.where(:year => year)

    income = 0
    expense = 0

    categories.each do |category|
      if category.is_expense then
        expense += account_hash[category.id]
      else
        income += account_hash[category.id]
      end
    end

    income += account_hash[INITIAL_BALANCE_KEY]

    hash[TOTAL_BALANCE_INCOME_KEY] = income
    hash[TOTAL_BALANCE_EXPENSE_KEY] = expense

    return hash
  end

  def get_initial_balances(journal_type, year, balance_type, grant_id = nil, unit_id = nil)
    hash = Hash.new

    if grant_id.nil?
      if unit_id.nil?
        sum = Journal.where(:year => year, :journal_type => journal_type).sum(balance_type)
      else
        sum = Journal.where(:year => year, :journal_type => journal_type, :unit_id => unit_id).sum(balance_type)
      end
    else
      if unit_id.nil?
        sum = JournalGrant.includes(:journal).where(grant_id: grant_id, journals: {year: year, journal_type: journal_type}).sum(balance_type)
      else
        sum = JournalGrant.includes(:journal).where(grant_id: grant_id, journals: {year: year, journal_type: journal_type, unit_id: unit_id}).sum(balance_type)
      end
    end

    hash[INITIAL_BALANCE_KEY] = sum

    return hash
  end

  # Income minus expense of the entries older than the report period. Added to the initial balance
  # of the journals it gives the balance from the first day of the period, so the balance one period
  # ends with is always the balance the next one starts with.
  def get_balance_change_before_period(journal_type, year, amount_type, grant_id = nil, unit_id = nil)
    return 0 if @report_period.nil?

    period_start = @report_period.first
    return 0 if period_start == period_start.beginning_of_year

    before_period = period_start.beginning_of_year..(period_start - 1.day)
    sums = get_categories_hash(journal_type, year, amount_type, grant_id, unit_id, before_period)

    Category.where(:year => year).to_a.sum do |category|
      category.is_expense ? -sums[category.id] : sums[category.id]
    end
  end

  # Sums of the items for every category of the year, by default from the entries of the report period
  def get_categories_hash(journal_type, year, amount_type, grant_id = nil, unit_id = nil, period = @report_period)
    hash = Hash.new

    categories = Category.where(:year => year)
    if unit_id.nil?
      journals = Journal.where(:year => year, :journal_type => journal_type)
    else
      journals = Journal.where(:year => year, :journal_type => journal_type, :unit_id => unit_id)
    end
    entries = Entry.where(:journal => journals)
    entries = entries.where(:date => period) unless period.nil?

    categories.each do |category|
      items = Item.where(:category => category, :entry => entries)

      if grant_id.nil?
        sum = items.sum(amount_type)
      else
        if category.from_grant && category.grant_id == grant_id
          sum = items.where(category: category).sum(amount_type)
        else
          sum = ItemGrant.where(grant_id: grant_id, item: items).sum(amount_type)
        end
      end

      hash[category.id] = sum
    end

    return hash
  end

  def get_report_start_date(report_year)
    return @report_period.first.strftime(REPORT_DATE_FORMAT) unless @report_period.nil?

    report_year.to_s + '-01-01'
  end

  def get_report_end_date(report_year)
    # a period given explicitly ends on its last day, also when that day is still to come - the sums
    # are counted to that day as well
    return @report_period.last.strftime(REPORT_DATE_FORMAT) unless @report_period.nil?

    if report_year.to_i == Time.now.year.to_i
      return Time.now.strftime("%Y-%m-%d")
    else
      return report_year.to_s + '-12-31'
    end
  end

  def get_time_postfix
    @generation_time.strftime('%Y%m%d%H%M%S')
  end

  def get_grant
    @selected_grant_id = params[:grant_id] || session[:current_grant_id]
    grant = Grant.find_by(id: @selected_grant_id)

    if grant.blank?
      grant = @grants.first

      redirect_to root_path if grant.nil?
    end

    session[:current_grant_id] = grant.id
    @selected_grant_id = grant.id

    return grant
  end
end
