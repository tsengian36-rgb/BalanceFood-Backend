class MenuItemSerializer < BaseSerializer
  def as_json(*)
    {
      id: record.id,
      name: record.name,
      description: record.description,
      price: record.price,
      category: record.category,
      available: record.available,
      restaurant_id: record.restaurant_id,
      restaurant_name: record.restaurant&.name,
      campus_name: record.restaurant&.campus&.name,
      permissions: MenuItemPolicy.new(viewer, record).permissions
    }
  end
end
