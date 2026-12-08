# Locales:
# - cualquiera (incluso sin sesión) ve el catálogo;
# - comercio y administrador crean locales;
# - un comercio solo edita/elimina los locales de los que es dueño; el administrador, todos.
class RestaurantPolicy < ApplicationPolicy
  def index? = true
  def show? = true
  def create? = admin? || merchant?
  def update? = admin? || owner?
  def destroy? = admin? || owner?
  def mine? = admin? || merchant?

  # Permisos que la API informa al cliente para mostrar u ocultar botones.
  def permissions
    { update: update?, destroy: destroy?, manage_menu: update? }
  end

  private

  def owner?
    merchant? && record.owner_id == user.id
  end

  class Scope < ApplicationPolicy::Scope
    # Locales que el usuario puede administrar ("Mis locales").
    def resolve
      if user&.admin? then scope.all
      elsif user&.merchant? then scope.where(owner_id: user.id)
      else scope.none
      end
    end
  end
end
