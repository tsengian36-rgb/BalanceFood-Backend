class User < ApplicationRecord
  has_secure_password

  # Roles definidos en la Tarea 0. Solo un administrador puede asignar el rol admin.
  enum :role, { student: 0, merchant: 1, admin: 2 }, validate: true
  SELF_ASSIGNABLE_ROLES = %w[student merchant].freeze

  has_many :expenses, dependent: :destroy
  has_many :restaurants, foreign_key: :owner_id, inverse_of: :owner, dependent: :nullify

  before_validation { self.email = email.to_s.strip.downcase }

  validates :name, presence: true, length: { maximum: 100 }
  validates :email, presence: true, uniqueness: true,
                    format: { with: URI::MailTo::EMAIL_REGEXP, message: "no tiene un formato válido", allow_blank: true }
  validates :password, length: { minimum: 8 }, if: -> { password.present? || new_record? }
  validates :monthly_allowance, numericality: { only_integer: true, greater_than_or_equal_to: 0,
                                                less_than_or_equal_to: 500_000 }

  # Total gastado en el mes calendario de la fecha dada.
  def spent_in_month(date = Date.current)
    expenses.where(spent_on: date.beginning_of_month..date.end_of_month).sum(:amount)
  end

  # Saldo disponible = monto mensual de la beca - gastos del mes (puede quedar negativo).
  def balance_for(date = Date.current)
    monthly_allowance - spent_in_month(date)
  end
end
