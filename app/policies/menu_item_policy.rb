# Platos: lectura pública; administrar la carta depende de poder administrar el local.
class MenuItemPolicy < ApplicationPolicy
  def index? = true
  def show? = true
  def create? = restaurant_policy.update?
  def update? = restaurant_policy.update?
  def destroy? = restaurant_policy.update?

  def permissions
    { update: update?, destroy: destroy? }
  end

  private

  def restaurant_policy
    @restaurant_policy ||= RestaurantPolicy.new(user, record.restaurant)
  end
end
