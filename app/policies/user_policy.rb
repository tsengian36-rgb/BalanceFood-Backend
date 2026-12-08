# Gestión de usuarios: exclusiva del administrador.
# Un administrador no puede quitarse a sí mismo el rol (evita dejar el sistema sin administradores).
class UserPolicy < ApplicationPolicy
  def index? = admin?
  def show? = admin?
  def update? = admin? && record.id != user.id
end
