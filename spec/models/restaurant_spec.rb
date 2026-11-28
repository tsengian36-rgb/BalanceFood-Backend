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
end
