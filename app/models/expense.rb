class Expense < ApplicationRecord
  belongs_to :user
  belongs_to :menu_item, optional: true

  # Al registrar el consumo de un plato, el monto y la descripción se completan desde la carta.
  before_validation :fill_from_menu_item, if: -> { menu_item.present? }

  validates :menu_item, presence: { message: "no existe" }, if: -> { menu_item_id.present? }
  validates :description, presence: true, length: { maximum: 200 }
  validates :amount, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: 200_000 }
  validates :spent_on, presence: true
  validate :spent_on_not_in_future

  scope :in_month, ->(date) { where(spent_on: date.beginning_of_month..date.end_of_month) }

  private

  def fill_from_menu_item
    self.amount = menu_item.price if amount.blank?
    self.description = "#{menu_item.name} — #{menu_item.restaurant.name}" if description.blank?
  end

  def spent_on_not_in_future
    return if spent_on.blank? || spent_on <= Date.current

    errors.add(:spent_on, "no puede ser una fecha futura")
  end
end
