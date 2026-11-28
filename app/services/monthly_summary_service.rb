# Resumen financiero del mes para el panel del estudiante:
# saldo disponible, presupuesto diario, ritmo de gasto y proyección a fin de mes.
class MonthlySummaryService
  def initialize(user, today: Date.current)
    @user = user
    @today = today
  end

  def call
    {
      month: @today.strftime("%Y-%m"),
      monthly_allowance: @user.monthly_allowance,
      spent: spent,
      balance: balance,
      remaining_business_days: remaining_days,
      daily_budget: daily_budget,
      status: BudgetRecommendationService.status_for(daily_budget),
      average_daily_spend: average_daily_spend,
      projected_end_balance: projected_end_balance,
      runs_out_on: runs_out_on&.iso8601,
      alert: alert,
      by_category: by_category,
      last_days: last_days
    }
  end

  private

  def month_expenses
    @month_expenses ||= @user.expenses.in_month(@today)
  end

  def spent
    @spent ||= month_expenses.sum(:amount)
  end

  def balance
    @user.monthly_allowance - spent
  end

  def remaining_days
    BusinessCalendar.remaining_in_month(@today)
  end

  def daily_budget
    return 0 if balance <= 0
    return balance if remaining_days.zero?

    (balance / remaining_days.to_f).floor
  end

  # Promedio gastado por día hábil transcurrido (incluye hoy).
  def average_daily_spend
    elapsed = BusinessCalendar.elapsed_in_month(@today)
    elapsed.zero? ? spent : (spent / elapsed.to_f).round
  end

  # Si sigue gastando al mismo ritmo en los días hábiles que quedan después de hoy.
  def projected_end_balance
    balance - (average_daily_spend * BusinessCalendar.upcoming_in_month(@today).size)
  end

  # Primer día hábil en que el saldo proyectado se vuelve negativo.
  def runs_out_on
    return @today if balance.negative?
    return nil if average_daily_spend.zero?

    remaining = balance
    BusinessCalendar.upcoming_in_month(@today).each do |day|
      remaining -= average_daily_spend
      return day if remaining.negative?
    end
    nil
  end

  def alert
    if balance.negative?
      { level: "danger", message: "Gastaste más que tu beca de este mes." }
    elsif runs_out_on
      { level: "warning",
        message: "Al ritmo actual tu saldo se agotaría el #{I18n.l(runs_out_on, format: '%d/%m')}. Intenta no superar #{clp(daily_budget)} por día." }
    elsif BudgetRecommendationService.status_for(daily_budget) == "critico"
      { level: "warning", message: "Tu presupuesto diario es bajo: prioriza menús económicos." }
    else
      { level: "ok", message: "Vas bien: tu saldo alcanza hasta fin de mes." }
    end
  end

  def clp(amount)
    "$#{ActiveSupport::NumberHelper.number_to_delimited(amount, delimiter: '.')}"
  end

  def by_category
    month_expenses.left_joins(:menu_item)
                  .group(Arel.sql("COALESCE(NULLIF(menu_items.category, ''), 'Otros')"))
                  .sum(:amount)
                  .map { |category, total| { category: category, total: total } }
                  .sort_by { |row| -row[:total] }
  end

  def last_days
    from = @today - 6
    totals = @user.expenses.where(spent_on: from..@today).group(:spent_on).sum(:amount)
    (from..@today).map { |day| { date: day.iso8601, total: totals[day] || 0 } }
  end
end
