# Gastos: cada usuario autenticado administra solo los suyos.
# El administrador puede verlos (soporte), pero no modificarlos.
class ExpensePolicy < ApplicationPolicy
  def index? = user.present?
  def create? = user.present?
  def show? = owner? || admin?
  def update? = owner?
  def destroy? = owner?

  private

  def owner?
    user.present? && record.user_id == user.id
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      scope.where(user_id: user.id)
    end
  end
end
