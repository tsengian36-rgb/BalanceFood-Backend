# Calcula el presupuesto diario según los días hábiles restantes del mes
# y devuelve un ranking de platos que el estudiante puede costear hoy.
class BudgetRecommendationService
  CRITICAL_LIMIT = 3000
  MEDIUM_LIMIT = 5000
  LIMIT = 20

  def self.status_for(daily_budget)
    if daily_budget < CRITICAL_LIMIT then "critico"
    elsif daily_budget < MEDIUM_LIMIT then "medio"
    else "holgado"
    end
  end

  def initialize(balance:, today: Date.current, campus_id: nil)
    @balance = [balance.to_i, 0].max
    @today = today
    @campus_id = campus_id
  end

  def remaining_days
    BusinessCalendar.remaining_in_month(@today)
  end

  def daily_budget
    days = remaining_days
    days.zero? ? @balance : (@balance / days.to_f).floor
  end

  def status
    self.class.status_for(daily_budget)
  end

  # Ranking: primero los platos que aprovechan mejor el presupuesto (más caros dentro del límite),
  # desempatando por nombre para que el orden sea estable.
  def items
    scope = MenuItem.available
                    .joins(:restaurant)
                    .includes(restaurant: :campus)
                    .where("menu_items.price <= ?", daily_budget)
    scope = scope.where(restaurants: { campus_id: @campus_id }) if @campus_id.present?
    scope.order(price: :desc, name: :asc).limit(LIMIT)
  end

  def call
    {
      balance: @balance,
      remaining_days: remaining_days,
      daily_budget: daily_budget,
      status: status,
      campus_id: @campus_id&.to_i,
      recommendations: items.map { |item| MenuItemSerializer.new(item).as_json }
    }
  end
end
