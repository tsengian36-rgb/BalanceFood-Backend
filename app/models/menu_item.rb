class MenuItem < ApplicationRecord
  MAX_PRICE = 100_000

  belongs_to :restaurant
  has_many :expenses, dependent: :nullify

  validates :name, presence: true, length: { maximum: 120 },
                   uniqueness: { scope: :restaurant_id, case_sensitive: false, message: "ya está en la carta de este local" }
  validates :price, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: MAX_PRICE }
  validates :category, length: { maximum: 60 }
  validates :description, length: { maximum: 500 }

  scope :available, -> { where(available: true) }
end
