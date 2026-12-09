require "rails_helper"

RSpec.describe Restaurant do
  it "no permite dos locales con el mismo nombre en un campus" do
    campus = create(:campus)
    create(:restaurant, name: "Casino", campus: campus)
    duplicate = build(:restaurant, name: "casino", campus: campus)
    expect(duplicate).not_to be_valid
  end

  it "solo acepta como dueño a un usuario comercio" do
    restaurant = build(:restaurant, owner: create(:student))
    expect(restaurant).not_to be_valid
    expect(restaurant.errors[:owner]).to be_present
  end

  it "exige latitud y longitud juntas" do
    restaurant = build(:restaurant, latitude: -33.4, longitude: nil)
    expect(restaurant).not_to be_valid
  end

  describe ".nearest_to" do
    it "ordena por distancia y deja al final los locales sin coordenadas" do
      lejos = create(:restaurant, name: "Lejos", latitude: -33.50, longitude: -70.70)
      cerca = create(:restaurant, name: "Cerca", latitude: -33.4666, longitude: -70.5980)
      sin_ubicacion = create(:restaurant, name: "Sin ubicación", latitude: nil, longitude: nil)

      result = Restaurant.nearest_to(-33.4665, -70.5982).to_a

      expect(result.map(&:name)).to eq([cerca.name, lejos.name, sin_ubicacion.name])
      expect(result.first.distance_km).to be < 0.1
      expect(result.second.distance_km).to be_within(1).of(11)
    end
  end

  describe ".with_cheapest_price" do
    it "calcula en SQL el precio disponible más barato de cada local" do
      con_carta = create(:restaurant)
      create(:menu_item, restaurant: con_carta, price: 3200)
      create(:menu_item, restaurant: con_carta, price: 2500)
      create(:menu_item, restaurant: con_carta, price: 900, available: false)
      sin_disponibles = create(:restaurant)
      create(:menu_item, restaurant: sin_disponibles, price: 1000, available: false)
      vacio = create(:restaurant)

      precios = Restaurant.with_cheapest_price.to_h { |r| [r.id, r.cheapest_price] }

      expect(precios).to eq(con_carta.id => 2500, sin_disponibles.id => nil, vacio.id => nil)
    end

    it "se combina con .nearest_to sin perder la distancia" do
      local = create(:restaurant, latitude: -33.4666, longitude: -70.5980)
      create(:menu_item, restaurant: local, price: 1800)

      result = Restaurant.with_cheapest_price.nearest_to(-33.4665, -70.5982).first

      expect(result.cheapest_price).to eq(1800)
      expect(result.distance_km).to be < 0.1
    end

    it "coincide con el cálculo en memoria" do
      local = create(:restaurant)
      [4200, 3100, 3600].each { |price| create(:menu_item, restaurant: local, price: price) }

      expect(Restaurant.with_cheapest_price.find(local.id).cheapest_price)
        .to eq(Restaurant.includes(:menu_items).find(local.id).cheapest_price)
    end
  end
end
