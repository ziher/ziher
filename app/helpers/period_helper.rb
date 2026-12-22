module PeriodHelper
  def period_date_text(date)
    "#{date.day} #{I18n.t('date.month_names', :locale => :pl)[date.month]}"
  end

  def journal_period_filter(journal, items = nil)
    { :url => journal_path(journal), :year => journal.year, :selection => { :items => items }.compact }
  end

  def inventory_period_filter(unit, year, items = nil)
    { :url => inventory_entries_path, :year => year, :selection => { :unit_id => unit.id, :year => year, :items => items }.compact }
  end

  def report_period_filter(url, year, unit_id = nil, grant_id = nil)
    { :url => url, :year => year, :selection => { :year => year, :unit_id => unit_id.presence, :grant_id => grant_id.presence }.compact }
  end

  def whole_year_path(url, year, selection = {})
    "#{url}?#{selection.merge(YearPeriod.to_params(YearPeriod.whole_year(year))).to_query}"
  end

  def period_heading(period)
    return if period.nil?

    content_tag(:span, "za okres od #{period.first} do #{period.last}", :class => 'text-uppercase') + tag(:br)
  end
end
