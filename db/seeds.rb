# Datos de demostración. Idempotente: se puede ejecutar varias veces (bin/rails db:seed).
# Usuarios de prueba (uno por rol), todos con contraseña Password123.
PASSWORD = "Password123".freeze

def upsert_user(email, attrs)
  User.find_or_initialize_by(email: email).tap do |u|
    u.assign_attributes(attrs.merge(password: PASSWORD))
    u.save!
  end
end

admin = upsert_user("admin@balancefood.cl", name: "Administración BalanceFood", role: :admin, monthly_allowance: 0)
casino = upsert_user("comercio@balancefood.cl", name: "Casino Don Lucho", role: :merchant, monthly_allowance: 0)
upsert_user("comercio2@balancefood.cl", name: "Café La Esquina", role: :merchant, monthly_allowance: 0)
student = upsert_user("estudiante@balancefood.cl", name: "Camila Rojas", role: :student, monthly_allowance: 47_000)

# Coordenadas aproximadas de dos sedes UTEM en Santiago.
campuses = {
  "Casa Central" => { address: "Dieciocho 161, Santiago", latitude: -33.4489, longitude: -70.6527 },
  "Campus Macul" => { address: "José Pedro Alessandri 1242, Ñuñoa", latitude: -33.4665, longitude: -70.5982 }
}.to_h do |name, attrs|
  [name, Campus.find_or_create_by!(name: name) { |c| c.assign_attributes(attrs) }]
end

catalog = [
  { name: "Casino Don Lucho", campus: "Campus Macul", owner: casino, category: "Casino",
    address: "Interior Campus Macul", lat: -33.4668, lng: -70.5979,
    description: "Menú del día con sopa, fondo y postre.",
    items: [["Menú del día", 3200, "Almuerzo"], ["Porotos con riendas", 3500, "Almuerzo"],
            ["Ensalada César", 2900, "Ensaladas"], ["Jugo natural", 1200, "Bebidas"]] },
  { name: "Sándwich Express", campus: "Campus Macul", owner: nil, category: "Comida rápida",
    address: "Av. Macul 3200", lat: -33.4702, lng: -70.5995,
    description: "Sándwiches y completos al paso.",
    items: [["Completo italiano", 2200, "Snack"], ["Barros Luco", 3300, "Almuerzo"],
            ["Churrasco palta", 3700, "Almuerzo"], ["Café americano", 1000, "Bebidas"]] },
  { name: "Sabor Vegano", campus: "Casa Central", owner: nil, category: "Vegetariano",
    address: "San Ignacio 25, Santiago", lat: -33.4495, lng: -70.6541,
    description: "Bowls, guisos y opciones veganas.",
    items: [["Bowl de quinoa", 4200, "Almuerzo"], ["Lasaña de verduras", 4500, "Almuerzo"],
            ["Wrap de falafel", 3600, "Almuerzo"]] },
  { name: "Cafetería Dieciocho", campus: "Casa Central", owner: casino, category: "Cafetería",
    address: "Dieciocho 120, Santiago", lat: -33.4482, lng: -70.6522,
    description: "Desayunos y colaciones para estudiantes.",
    items: [["Desayuno estudiante", 1800, "Desayuno"], ["Pastel de choclo", 3900, "Almuerzo"],
            ["Cazuela de vacuno", 3600, "Almuerzo"], ["Té con queque", 1300, "Snack"]] }
]

catalog.each do |data|
  restaurant = Restaurant.find_or_initialize_by(name: data[:name], campus: campuses.fetch(data[:campus]))
  restaurant.update!(owner: data[:owner], category: data[:category], address: data[:address],
                     description: data[:description], latitude: data[:lat], longitude: data[:lng])
  data[:items].each do |name, price, category|
    restaurant.menu_items.find_or_create_by!(name: name) { |m| m.price = price; m.category = category }
  end
end

# Algunos gastos del mes en curso para que el panel tenga datos.
today = Date.current
menu = MenuItem.where(name: ["Menú del día", "Completo italiano", "Bowl de quinoa"]).index_by(&:name)
[[menu["Menú del día"], 0], [menu["Completo italiano"], 1], [menu["Bowl de quinoa"], 2]].each do |item, days_ago|
  date = [today - days_ago, today.beginning_of_month].max
  student.expenses.find_or_create_by!(menu_item: item, spent_on: date)
end

puts "Seeds listos: #{User.count} usuarios, #{Campus.count} campus, #{Restaurant.count} locales, " \
     "#{MenuItem.count} platos, #{Expense.count} gastos. Admin: #{admin.email}"
