module ReportsHelper
  def get_formatted_amount(amount, placeholder_for_zero = "0")
    return (amount == 0) ? placeholder_for_zero : number_with_precision(amount, :precision => 2).to_s
  end

  # Mark of a report that covers only a part of the year, shown under its heading. The chosen
  # period is remembered between the reports, so a report opened from the menu can be narrowed
  # without anything chosen on its page - the mark says so before the numbers are read or printed.
  def period_label
    return if @report_period.nil?

    content_tag(:span, "część roku: od #{@report_start_date} do #{@report_end_date}", :class => 'label label-warning report-period-label')
  end

  # Options of the two lists the period of a report is chosen with: the months of the year, with
  # the first day of the month as the value in the list of the beginnings (:from) and the last day
  # in the list of the ends (:to). The reports themselves take any dates, so a period that does not
  # begin or end with a month (from a link) gets its date as one more option.
  def period_options(year, edge, selected_date)
    date_format = ReportsController::REPORT_DATE_FORMAT
    # the names are in the genitive ("stycznia"), which is what "od ... do ..." needs
    month_names = I18n.t('date.month_names', :locale => :pl)

    options = (1..12).map do |month|
      first_day = Date.new(year, month, 1)
      [month_names[month], (edge == :from ? first_day : first_day.end_of_month).strftime(date_format)]
    end

    selected = selected_date.strftime(date_format)
    options << [selected, selected] unless options.any? { |_, date| date == selected }

    options_for_select(options.sort_by { |_, date| date }, selected)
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
