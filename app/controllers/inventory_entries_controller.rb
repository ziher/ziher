class InventoryEntriesController < ApplicationController

  include Pagy::Backend

  # GET /inventory_entries
  # GET /inventory_entries.json
  def index
    @user_units = Unit.find_by_user(current_user)

    if @user_units.empty?
      redirect_to inventory_entries_no_units_path
      return
    end

    if (! params[:unit_id].blank?)
      session[:current_unit_id] = params[:unit_id].to_i
    end

    if (session[:current_unit_id])
      @unit = Unit.find(session[:current_unit_id])
    else
      @unit = @user_units.first
      session[:current_unit_id] = @unit.id
    end

    all_years = (! params[:year].blank?) && params[:year].to_i == 0
    show_all = all_years && !request.format.html?

    if (! params[:year].blank?) && !all_years
      session[:current_year] = params[:year].to_i
    end

    if show_all
      current_year = Time.now.year
    elsif session[:current_year].to_i > 0
      current_year = session[:current_year].to_i
    else
      current_year = Time.now.year
      session[:current_year] = current_year
    end

    journal_type = JournalType.find(JournalType::FINANCE_TYPE_ID)
    @years = @unit.find_journal_years(journal_type).sort!

    authorize! :view_unit_entries, @unit

    @period = selected_period(current_year) unless show_all
    return if performed?

    @current_year = current_year

    @inventory_entries_all = InventoryEntry.where(:unit_id => @unit.id).order('date', 'id')
    @inventory_entries_current_year = InventoryEntry.where(:unit_id => @unit.id).by_year(current_year).order('date', 'id')
    entries_before_period = @period.nil? ? 0 : @inventory_entries_current_year.where('date < ?', @period.first).count
    @entries_outside_period = @period.nil? ? 0 : @inventory_entries_current_year.where.not(:date => @period).count
    @inventory_entries_current_year = @inventory_entries_current_year.where(:date => @period) unless @period.nil?

    if params[:items].blank?
      @items = nil
      @inventory_entries = @inventory_entries_current_year
      @page = 0
    else
      @items = params[:items].to_i
      @pagy, @inventory_entries = pagy(@inventory_entries_current_year, page: params[:page], items: @items)
      @page = @pagy.page
    end

    @sum_total_value = @inventory_entries_current_year.map(&:signed_total_value).sum

    @start_position = (@page < 1 ? 0 : (@page - 1) * @items.to_i) + entries_before_period

    oldest_ziher_year = 2005

    inventoryVerifier = InventoryEntryVerifier.new(@unit)
    years_to_verify = (oldest_ziher_year..Time.now.year).to_a
    unless inventoryVerifier.verify(years_to_verify)
      flash.now[:alert] = inventoryVerifier.errors.values.join("<br/><br/>")
      puts inventoryVerifier.errors.values
    end

    respond_to do |format|
      format.html {
        @pdf_inventory_link = inventory_entries_path(period_params.merge(:format => :pdf, :year => current_year))
        @pdf_year_inventory_link = inventory_entries_path(:format => :pdf, :year => current_year)
        @pdf_all_inventory_link = inventory_entries_path(:format => :pdf, :year => "0")

        @csv_inventory_link = inventory_entries_path(period_params.merge(:format => :csv, :year => current_year))
        @csv_year_inventory_link = inventory_entries_path(:format => :csv, :year => current_year)
        @csv_all_inventory_link = inventory_entries_path(:format => :csv, :year => "0")

        render 'index'
      }
      format.pdf {
        @generation_time = Time.now

        if (show_all)
          @inventory_entries = @inventory_entries_all
          @sum_total_value = @inventory_entries_all.map(&:signed_total_value).sum
          year_from = @years.first
          year_to = current_year
          @years_label = "lata #{year_from}-#{year_to}"
        else
          @inventory_entries = @inventory_entries_current_year
          @years_label = "#{current_year} rok"
        end

        render pdf: "ksiazka_inwentarzowa_#{current_year.to_s}_#{get_time_postfix}",
               template: 'inventory_entries/index',
               show_as_html: false,
               orientation: 'Landscape',
               footer: { left: "#{current_user.email}, #{Time.now.strftime ('%Y-%m-%d %H:%M:%S')}",
                         center: "ziher.zhr.pl#{ENV['RAILS_RELATIVE_URL_ROOT']}",
                         right: 'Strona [page] z [topage]',
                         font_size: 8
               }
      }
      format.csv {

        if (show_all)
          @inventory_entries = @inventory_entries_all
          @sum_total_value = @inventory_entries_all.map(&:signed_total_value).sum
          year_from = @years.first
          year_to = current_year
          @years_label = "lata #{year_from}-#{year_to}"
        else
          @inventory_entries = @inventory_entries_current_year
          @years_label = "#{current_year} rok"
        end

        filename = "ZiHeR - #{@unit.full_name.gsub('"', '\'')} - ksiazka inwentarzowa za #{@years_label}#{period_filename_suffix}.csv"

        response.headers['Content-Type'] = 'text/csv'
        response.headers['Content-Disposition'] = "attachment; filename=\"#{filename}\""

        render template: 'inventory_entries/show'
      }
    end
  end

  # GET /inventory_entries/1
  # GET /inventory_entries/1.json
  def show
    @inventory_entry = InventoryEntry.find(params[:id])
    authorize! :read, @inventory_entry

    respond_to do |format|
      format.html # show.html.erb
      format.json { render json: @inventory_entry }
    end
  end

  # GET /inventory_entries/new
  # GET /inventory_entries/new.json
  def new
    @unit = find_unit_for_new_entry

    # no unit in the url, in the session nor assigned to the user - let index handle it
    # (it redirects to the "no units" page); the form and the authorization need a unit
    if @unit.nil?
      redirect_to inventory_entries_path
      return
    end

    @inventory_entry = InventoryEntry.new(:is_expense => params[:is_expense])

    @inventory_entry.unit = @unit

    authorize! :create, @inventory_entry

    respond_to do |format|
      format.html # new.html.erb
      format.json { render json: @inventory_entry }
    end
  end

  # GET /inventory_entries/1/edit
  def edit
    @inventory_entry = InventoryEntry.find(params[:id])
    @unit = Unit.find_by_id(@inventory_entry.unit_id || session[:current_unit_id])

    authorize! :update, @inventory_entry
  end

  # POST /inventory_entries
  # POST /inventory_entries.json
  def create
    @inventory_entry = InventoryEntry.new(inventory_entries_params)
    # the form (rendered again when validation fails) needs the unit of the entry
    @unit = @inventory_entry.unit || find_unit_for_new_entry
    authorize! :create, @inventory_entry

    respond_to do |format|
      if @inventory_entry.save
        format.html do
          redirect_to @inventory_entry, notice: 'Wpis utworzony.'
          warn_about_entry_outside_period(@inventory_entry.date, helpers.inventory_period_filter(@inventory_entry.unit, @inventory_entry.date.year))
        end
        format.json { render json: @inventory_entry, status: :created, location: @inventory_entry }
      else
        format.html { render action: "new" }
        format.json { render json: @inventory_entry.errors, status: :unprocessable_entity }
      end
    end
  end

  # PUT /inventory_entries/1
  # PUT /inventory_entries/1.json
  def update
    @inventory_entry = InventoryEntry.find(params[:id])
    @unit = Unit.find_by_id(@inventory_entry.unit_id || session[:current_unit_id])

    authorize! :update, @inventory_entry

    respond_to do |format|
      if @inventory_entry.update(inventory_entries_params)
        format.html do
          redirect_to @inventory_entry, notice: 'Zmiany zapisane.'
          warn_about_entry_outside_period(@inventory_entry.date, helpers.inventory_period_filter(@inventory_entry.unit, @inventory_entry.date.year))
        end
        format.json { head :ok }
      else
        format.html { render action: "edit" }
        format.json { render json: @inventory_entry.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /inventory_entries/1
  # DELETE /inventory_entries/1.json
  def destroy
    @inventory_entry = InventoryEntry.find(params[:id])
    authorize! :delete, @inventory_entry

    @inventory_entry.destroy

    respond_to do |format|
      format.html { redirect_to inventory_entries_url }
      format.json { head :ok }
    end
  end

  # GET /inventory_entries/fixed_assets_report
  def fixed_assets_report
    unless current_user.is_superadmin
      redirect_to root_path, alert: I18n.t(:default, :scope => :unauthorized)
      return
    end

    @inventory_entries = InventoryEntry.all.to_a.sort_by!{|entry| entry.date}

    render 'fixed_assets_report', :formats => [:csv]

    response.headers['Content-Type'] = 'text/csv"'
    response.headers['Content-Disposition'] = 'attachment; filename="spis_z_natury.csv"'
  end

  def no_units_to_show
    flash.now[:info] = "Nie masz przypisanej żadnej jednostki, skontaktuj się z administratorem."

    respond_to do |format|
      format.html # no_units_to_show.html.erb
    end
  end

  private

  # Unit for a new inventory entry, resolved like index does: the one from the url, then the one
  # remembered in the session (set by index / journals), then the first unit of the user (remembered
  # in the session from now on). nil when the user has no units at all.
  def find_unit_for_new_entry
    unit = Unit.find_by_id(params[:unit_id] || session[:current_unit_id])

    if unit.nil?
      unit = Unit.find_by_user(current_user).first
      session[:current_unit_id] = unit.id unless unit.nil?
    end

    unit
  end

  def inventory_entries_params
    if params[:inventory_entry]
      params.require(:inventory_entry).permit(:date, :stock_number, :name, :document_number, :amount, :is_expense,
                                              :total_value, :unit_id, :inventory_source_id, :remark)
    end
  end

  def get_time_postfix
    @generation_time.strftime('%Y%m%d%H%M%S')
  end

end
