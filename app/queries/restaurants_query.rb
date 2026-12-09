# Query object del catálogo de locales.
#
# Reúne en un solo lugar los filtros, el orden y la carga de asociaciones que usan
# GET /restaurants (catálogo público y "Cerca de mí") y GET /restaurants/mine.
# El controlador solo autoriza, arma la consulta y serializa.
#
#   RestaurantsQuery.new(campus_id: 1, q: "casino").call
#   RestaurantsQuery.new(lat: -33.46, lng: -70.59).call                # ordena por cercanía
#   RestaurantsQuery.new(scope: policy_scope(Restaurant)).call          # "Mis locales"
class RestaurantsQuery
  FILTERS = %i[campus_id category q lat lng].freeze

  # Acepta los filtros como hash (p. ej. los params permitidos del controlador) o como keywords.
  def initialize(filters = {}, scope: Restaurant.all, **keyword_filters)
    @filters = filters.to_h.merge(keyword_filters).symbolize_keys.slice(*FILTERS)
    @scope = scope
  end

  def call
    # El precio más barato lo calcula PostgreSQL: no se cargan los platos de cada local.
    relation = @scope.includes(:campus).with_cheapest_price
    relation = relation.where(campus_id: @filters[:campus_id]) if @filters[:campus_id].present?
    relation = relation.where(category: @filters[:category]) if @filters[:category].present?
    relation = relation.search(@filters[:q]) if @filters[:q].present?
    coordinates? ? relation.nearest_to(@filters[:lat], @filters[:lng]) : relation.order(:name)
  end

  private

  def coordinates?
    Float(@filters[:lat], exception: false) && Float(@filters[:lng], exception: false) ? true : false
  end
end
