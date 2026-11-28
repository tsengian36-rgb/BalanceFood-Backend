class CampusSerializer < BaseSerializer
  def as_json(*)
    {
      id: record.id,
      name: record.name,
      address: record.address,
      latitude: record.latitude&.to_f,
      longitude: record.longitude&.to_f,
      restaurants_count: options[:counts]&.fetch(record.id, 0)
    }.compact
  end
end
