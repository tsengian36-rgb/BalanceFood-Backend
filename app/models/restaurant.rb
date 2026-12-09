class Restaurant < ApplicationRecord
  EARTH_RADIUS_KM = 6371.0

  belongs_to :campus
  belongs_to :owner, class_name: "User", optional: true, inverse_of: :restaurants
  has_many :menu_items, dependent: :destroy

  validates :name, presence: true, length: { maximum: 120 },
                   uniqueness: { scope: :campus_id, case_sensitive: false, message: "ya existe en este campus" }
  validates :category, :address, length: { maximum: 120 }
  validates :latitude, numericality: { in: -90..90 }, allow_nil: true
  validates :longitude, numericality: { in: -180..180 }, allow_nil: true
  validate :coordinates_come_in_pairs
  validate :owner_must_be_merchant

  scope :search, ->(text) { where("restaurants.name ILIKE ?", "%#{sanitize_sql_like(text)}%") }

  # Ordena por distancia (fórmula de Haversine) y expone `distance_km` en cada registro.
  # Los locales sin coordenadas quedan al final.
  scope :nearest_to, lambda { |lat, lng|
    # Los "?" se reemplazan en orden: latitud, latitud, longitud del usuario.
    distance = sanitize_sql_array([<<~SQL.squish, lat.to_f, lat.to_f, lng.to_f])
      (#{EARTH_RADIUS_KM} * 2 * ASIN(SQRT(
        POWER(SIN(RADIANS(restaurants.latitude - ?) / 2), 2) +
        COS(RADIANS(?)) * COS(RADIANS(restaurants.latitude)) *
        POWER(SIN(RADIANS(restaurants.longitude - ?) / 2), 2)
      )))
    SQL
    select_with("#{distance} AS distance_km")
      .reorder(Arel.sql("restaurants.latitude IS NULL, distance_km ASC"))
  }

  # Precio del plato disponible más barato, calculado por PostgreSQL en la misma consulta.
  # La subconsulta usa el índice parcial menu_items (restaurant_id, price) WHERE available,
  # así que no hace falta cargar la carta completa en memoria (ver docs/PERFORMANCE.md).
  scope :with_cheapest_price, lambda {
    select_with(<<~SQL.squish)
      (SELECT MIN(menu_items.price) FROM menu_items
        WHERE menu_items.restaurant_id = restaurants.id AND menu_items.available) AS cheapest_price
    SQL
  }

  # Agrega una columna calculada sin perder restaurants.* (select es acumulativo en ActiveRecord).
  def self.select_with(column)
    relation = all
    relation = relation.select(arel_table[Arel.star]) if relation.select_values.empty?
    relation.select(Arel.sql(column))
  end

  def distance_km
    value = attributes["distance_km"]
    value&.to_f&.round(2)
  end

  # Con .with_cheapest_price viene calculado por SQL; si no, se obtiene de la carta en memoria.
  def cheapest_price
    return self[:cheapest_price] if has_attribute?(:cheapest_price)

    menu_items.select(&:available).map(&:price).min
  end

  private

  def coordinates_come_in_pairs
    return if latitude.nil? == longitude.nil?

    errors.add(:base, "Latitud y longitud deben indicarse juntas")
  end

  def owner_must_be_merchant
    return if owner.nil? || owner.merchant?

    errors.add(:owner, "debe tener rol comercio")
  end
end
