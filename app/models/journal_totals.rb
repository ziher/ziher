class JournalTotals
  def initialize(journal, period = nil)
    @journal = journal
    @period = period || YearPeriod.whole_year(journal.year)
  end

  def initial_balance
    starts_with_year? ? @journal.initial_balance : @journal.get_balance(day_before)
  end

  def initial_balance_one_percent
    starts_with_year? ? @journal.initial_balance_one_percent : @journal.get_balance_one_percent(day_before)
  end

  def initial_balance_for_grant(grant)
    starts_with_year? ? @journal.initial_balance_for_grant(grant) : @journal.get_balance_for_grant(grant, day_before)
  end

  def get_sum_for_category(category)
    sum_in_period { |to_date| @journal.get_sum_for_category(category, to_date) }
  end

  def get_sum_one_percent_for_category(category)
    sum_in_period { |to_date| @journal.get_sum_one_percent_for_category(category, to_date) }
  end

  def get_sum_for_grant_in_category(grant, category)
    sum_in_period { |to_date| @journal.get_sum_for_grant_in_category(grant, category, to_date) }
  end

  def get_income_sum
    sum_in_period { |to_date| @journal.get_income_sum(to_date) }
  end

  def get_expense_sum
    @expense_sum ||= sum_in_period { |to_date| @journal.get_expense_sum(to_date) }
  end

  def get_expense_sum_one_percent
    sum_in_period { |to_date| @journal.get_expense_sum_one_percent(to_date) }
  end

  def get_expense_sum_for_grant(grant)
    sum_in_period { |to_date| @journal.get_expense_sum_for_grant(grant, to_date) }
  end

  def get_final_balance
    @final_balance ||= ends_with_year? ? @journal.get_final_balance : @journal.get_balance(@period.last)
  end

  def get_final_balance_one_percent
    ends_with_year? ? @journal.get_final_balance_one_percent : @journal.get_balance_one_percent(@period.last)
  end

  def get_final_balance_for_grant(grant)
    @journal.get_balance_for_grant(grant, @period.last)
  end

  private

  def sum_in_period
    sum = yield(@period.last)
    sum -= yield(day_before) unless starts_with_year?
    sum
  end

  def starts_with_year?
    @period.first == @period.first.beginning_of_year
  end

  def ends_with_year?
    @period.last == @period.last.end_of_year
  end

  def day_before
    @period.first - 1.day
  end
end
