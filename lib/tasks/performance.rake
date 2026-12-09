# Datos de carga para medir el rendimiento del catálogo (ver docs/PERFORMANCE.md).
#
#   bin/rails perf:seed                         # 150 locales x 40 platos (por defecto)
#   PERF_RESTAURANTS=300 PERF_ITEMS=60 bin/rails perf:seed
#   bin/rails perf:clean                        # borra solo los datos de carga
#
# Simula el crecimiento del catálogo: muchos locales cercanos a las sedes, cada uno con su carta.
# Usa insert_all para crear miles de filas en segundos. Es idempotente: primero limpia lo anterior.
namespace :perf do
  prefix = "[carga]"
  categories = ["Casino", "Comida rápida", "Cafetería", "Vegetariano", "Minimarket"]
  item_categories = %w[Almuerzo Desayuno Snack Bebidas Ensaladas]

  desc "Crea locales y platos de carga para las mediciones de rendimiento"
  task seed: :environment do
    Rake::Task["perf:clean"].invoke
    restaurants = Integer(ENV.fetch("PERF_RESTAURANTS", 150))
    items = Integer(ENV.fetch("PERF_ITEMS", 40))
    campuses = Campus.order(:id).to_a
    abort "Primero ejecuta bin/rails db:seed (no hay campus)" if campuses.empty?

    now = Time.current
    rows = Array.new(restaurants) do |i|
      campus = campuses[i % campuses.size]
      { name: format("%s Local %03d", prefix, i + 1), category: categories[i % categories.size],
        address: "Dirección de prueba #{i + 1}", description: "Local generado para pruebas de carga.",
        campus_id: campus.id,
        latitude: campus.latitude.to_f + (((i * 37) % 200) - 100) / 10_000.0,
        longitude: campus.longitude.to_f + (((i * 53) % 200) - 100) / 10_000.0,
        created_at: now, updated_at: now }
    end
    ids = Restaurant.insert_all!(rows, returning: [:id]).rows.flatten

    menu_rows = ids.each_with_index.flat_map do |restaurant_id, r|
      Array.new(items) do |j|
        { restaurant_id: restaurant_id, name: "Plato #{j + 1}", category: item_categories[j % item_categories.size],
          description: "Plato de prueba", price: 1_000 + (((r * 31) + (j * 97)) % 50) * 100,
          available: (j % 7) != 0, created_at: now, updated_at: now }
      end
    end
    menu_rows.each_slice(5_000) { |slice| MenuItem.insert_all!(slice) }

    puts "Datos de carga: #{ids.size} locales y #{menu_rows.size} platos " \
         "(total: #{Restaurant.count} locales, #{MenuItem.count} platos)"
  end

  desc "Elimina los locales y platos de carga"
  task clean: :environment do
    scope = Restaurant.where("name LIKE ?", "#{prefix}%")
    items = MenuItem.where(restaurant_id: scope.select(:id))
    Expense.where(menu_item_id: items.select(:id)).update_all(menu_item_id: nil)
    items.delete_all
    deleted = scope.delete_all
    puts "Datos de carga eliminados (#{deleted} locales)" if deleted.positive?
  end
end
