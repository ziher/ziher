module PeriodFilter
  extend ActiveSupport::Concern

  WRONG_PERIOD = 'Niepoprawny okres - daty należy podać w formacie RRRR-MM-DD, obie muszą być z wybranego roku, a data początkowa nie może być późniejsza niż końcowa. Pokazano cały rok.'

  included do
    after_action :forget_period_of_another_year
  end

  private

  def selected_period(year)
    if params[:from].blank? && params[:to].blank?
      return request.format.html? ? remembered_period(year) : nil
    end

    period = YearPeriod.parse(year, params[:from], params[:to]) unless year.nil?
    return reject_period if period.nil?

    period = nil if YearPeriod.whole_year?(period)
    remember_period(period) if request.format.html?
    period
  end

  def period_params
    YearPeriod.to_params(@period)
  end

  def period_filename_suffix(separator = " ")
    @period.nil? ? "" : ["", "od", period_params[:from], "do", period_params[:to]].join(separator)
  end

  def remembered_period(year)
    remembered = session[:period]
    return nil if remembered.nil? || remembered["year"] != year

    YearPeriod.parse(year, remembered["from"], remembered["to"])
  end

  def remember_period(period)
    if period.nil?
      session.delete(:period)
    else
      session[:period] = { "year" => period.first.year }.merge(YearPeriod.to_params(period).stringify_keys)
    end
  end

  def reject_period
    if request.format.html?
      session.delete(:period)
      query = request.query_parameters.except(:from, :to).to_query
      redirect_to [request.path, query.presence].compact.join("?"), flash: { wrong_period: WRONG_PERIOD }
    else
      head :bad_request
    end

    nil
  end

  def forget_period_of_another_year
    session.delete(:period) if session[:period] && session[:period]["year"] != session[:current_year].to_i
  end

  def warn_about_entry_outside_period(date, period_filter)
    period = remembered_period(period_filter[:year])
    return if period.nil? || period.cover?(date)

    whole_year_path = helpers.whole_year_path(*period_filter.values_at(:url, :year, :selection))
    flash[:warning] = "Wpis ma datę #{date}, a książka pokazuje część roku od #{helpers.period_date_text(period.first)} do #{helpers.period_date_text(period.last)} - po powrocie do książki nie będzie go widać. " +
                      helpers.link_to('Pokaż książkę za cały rok', whole_year_path, :class => 'report-period-whole-year')
  end
end
