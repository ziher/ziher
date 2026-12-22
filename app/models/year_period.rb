module YearPeriod
  DATE_FORMAT = "%Y-%m-%d"
  DATE_PATTERN = /\A\d{4}-\d{2}-\d{2}\z/

  def self.parse(year, from_param, to_param)
    from = from_param.blank? ? whole_year(year).first : parse_date(from_param)
    to = to_param.blank? ? whole_year(year).last : parse_date(to_param)

    return nil if from.nil? || to.nil? || from.year != year || to.year != year || from > to

    from..to
  end

  def self.parse_date(value)
    return nil unless value.is_a?(String) && DATE_PATTERN.match?(value)

    Date.strptime(value, DATE_FORMAT)
  rescue ArgumentError
    nil
  end

  def self.whole_year(year)
    Date.new(year, 1, 1)..Date.new(year, 12, 31)
  end

  def self.whole_year?(period)
    period == whole_year(period.first.year)
  end

  def self.to_params(period)
    return {} if period.nil?

    { :from => period.first.strftime(DATE_FORMAT), :to => period.last.strftime(DATE_FORMAT) }
  end
end
