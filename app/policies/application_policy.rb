# Política base: todo denegado salvo que la política concreta lo permita.
# `user` puede ser nil en endpoints públicos (catálogo).
class ApplicationPolicy
  attr_reader :user, :record

  def initialize(user, record)
    @user = user
    @record = record
  end

  def index? = false
  def show? = false
  def create? = false
  def update? = false
  def destroy? = false

  private

  def admin? = user&.admin? || false
  def merchant? = user&.merchant? || false
  def student? = user&.student? || false

  class Scope
    def initialize(user, scope)
      @user = user
      @scope = scope
    end

    def resolve
      raise NotImplementedError, "#{self.class} debe implementar #resolve"
    end

    private

    attr_reader :user, :scope
  end
end
