# Campus: lectura pública; solo administradores los crean, editan o eliminan.
class CampusPolicy < ApplicationPolicy
  def index? = true
  def show? = true
  def create? = admin?
  def update? = admin?
  def destroy? = admin?
end
