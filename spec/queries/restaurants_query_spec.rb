require "rails_helper"

RSpec.describe RestaurantsQuery do
  let(:macul) { create(:campus, name: "Campus Macul") }
  let(:central) { create(:campus, name: "Casa Central") }
  let!(:casino) { create(:restaurant, name: "Casino Don Lucho", category: "Casino", campus: macul, latitude: -33.4668, longitude: -70.5979) }
  let!(:cafe) { create(:restaurant, name: "Café Dieciocho", category: "Cafetería", campus: central, latitude: -33.4482, longitude: -70.6522) }
  let!(:sandwich) { create(:restaurant, name: "Sándwich Express", category: "Comida rápida", campus: macul, latitude: nil, longitude: nil) }

  it "sin filtros devuelve todo el catálogo ordenado por nombre" do
    expect(described_class.new.call.map(&:name)).to eq(["Café Dieciocho", "Casino Don Lucho", "Sándwich Express"])
  end

  it "filtra por campus, categoría y texto" do
    expect(described_class.new(campus_id: macul.id).call).to contain_exactly(casino, sandwich)
    expect(described_class.new(category: "Cafetería").call).to contain_exactly(cafe)
    expect(described_class.new(q: "don lu").call).to contain_exactly(casino)
  end

  it "combina filtros" do
    expect(described_class.new(campus_id: macul.id, category: "Casino").call).to contain_exactly(casino)
  end

  it "con coordenadas ordena por cercanía y expone distance_km" do
    result = described_class.new(lat: "-33.4665", lng: "-70.5982").call.to_a
    expect(result.map(&:name)).to eq(["Casino Don Lucho", "Café Dieciocho", "Sándwich Express"])
    expect(result.first.distance_km).to be < 0.1
  end

  it "ignora coordenadas inválidas o incompletas y ordena por nombre" do
    expect(described_class.new(lat: "abc", lng: "-70.5").call.first).to eq(cafe)
    expect(described_class.new(lat: "-33.4").call.first).to eq(cafe)
  end

  it "ignora claves que no son filtros" do
    expect(described_class.new(owner_id: 1, admin: true).call.size).to eq(3)
  end

  it "parte del scope recibido (por ejemplo, el de Pundit para 'Mis locales')" do
    expect(described_class.new(scope: Restaurant.where(campus: central)).call).to contain_exactly(cafe)
  end
end
