module ReportsHelper
  def get_formatted_amount(amount, placeholder_for_zero = "0")
    return (amount == 0) ? placeholder_for_zero : number_with_precision(amount, :precision => 2).to_s
  end

  # Mark of a report that covers only a part of the year, shown in the line of its period. The chosen
  # period is remembered between the reports, so a report opened from the menu can be narrowed
  # without anything chosen on its page - the mark says so before the numbers are read or printed.
  def period_label
    return if @report_period.nil?

    content_tag(:span, "część roku: od #{@report_start_date} do #{@report_end_date}", :class => 'label label-warning report-period-label')
  end

  # A date of the report period the way its button shows it: the day and the month ("31 października").
  # The year is not there - it is the year selected for the report.
  def period_date_text(date)
    # the names of the months are in the genitive, which is what a date needs
    "#{date.day} #{I18n.t('date.month_names', :locale => :pl)[date.month]}"
  end

  # Query string (starting with &) that keeps the period of the displayed report in a link changing
  # something else, together with the given selections (unit, grant) - so that such a link does not
  # depend on what was selected in another browser tab in the meantime.
  # Empty for the whole year reports - their links stay as they were.
  def period_query(kept_selections = {})
    return "" if @period_params.empty?

    "&" + @period_params.merge(kept_selections.compact_blank).to_query
  end
end
