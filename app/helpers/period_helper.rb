module PeriodHelper
  def period_date_text(date)
    "#{date.day} #{I18n.t('date.month_names', :locale => :pl)[date.month]}"
  end

  def report_period_filter(url, year, unit_id = nil, grant_id = nil)
    { :url => url, :year => year, :selection => { :year => year, :unit_id => unit_id.presence, :grant_id => grant_id.presence }.compact }
  end

  def whole_year_path(url, year, selection = {})
    "#{url}?#{selection.merge(YearPeriod.to_params(YearPeriod.whole_year(year))).to_query}"
  end
end
