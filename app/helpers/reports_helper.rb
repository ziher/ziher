module ReportsHelper
  def get_formatted_amount(amount, placeholder_for_zero = "0")
    return (amount == 0) ? placeholder_for_zero : number_with_precision(amount, :precision => 2).to_s
  end

  # Query string (starting with &) that keeps the period of the displayed report in a link changing
  # something else, together with the given selections (unit, grant) - so that such a link does not
  # depend on what was selected in another browser tab in the meantime.
  # Empty for the whole year reports - their links stay as they were.
  def period_query(kept_selections = {})
    return "" if @period.nil?

    "&" + YearPeriod.to_params(@period).merge(:year => @period_year).merge(kept_selections.compact_blank).to_query
  end
end
