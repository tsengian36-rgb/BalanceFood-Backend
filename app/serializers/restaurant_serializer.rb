class RestaurantSerializer < BaseSerializer
  def as_json(*)
    data = {
      id: record.id,
      name: record.name,
      category: record.category,
      address: record.address,
      description: record.description,
      latitude: record.latitude&.to_f,
      longitude: record.longitude&.to_f,
      campus: { id: record.campus_id, name: record.campus&.name },
      owner_id: record.owner_id,
      permissions: RestaurantPolicy.new(viewer, record).permissions
    }
    data[:distance_km] = record.distance_km if record.has_attribute?(:distance_km)
    if options[:with_menu]
      data[:menu_items] = MenuItemSerializer.collection(record.menu_items.sort_by(&:name), viewer: viewer)
    else
      data[:cheapest_price] = record.cheapest_price if cheapest_price_known?
    end
    data
  end

  private

  # En listados el precio viene precalculado por SQL (Restaurant.with_cheapest_price);
  # si la carta ya está cargada (p. ej. tras editar un local) se calcula en memoria.
  def cheapest_price_known?
    record.has_attribute?(:cheapest_price) || record.association(:menu_items).loaded?
  end
end
