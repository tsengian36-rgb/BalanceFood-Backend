require "rails_helper"

# Regresión de rendimiento (docs/PERFORMANCE.md): los listados del catálogo no deben
# cargar los platos de cada local solo para mostrar el precio más barato.
RSpec.describe "Rendimiento del catálogo", type: :request do
  let(:campus) { create(:campus) }

  before do
    3.times do |i|
      restaurant = create(:restaurant, campus: campus, name: "Local #{i}")
      [2500, 1900, 4100].each { |price| create(:menu_item, restaurant: restaurant, price: price + i) }
    end
  end

  def instantiated_records
    counts = Hash.new(0)
    callback = ->(*, payload) { counts[payload[:class_name]] += payload[:record_count] }
    ActiveSupport::Notifications.subscribed(callback, "instantiation.active_record") { yield }
    counts
  end

  it "GET /restaurants informa el precio más barato sin instanciar platos" do
    counts = instantiated_records { get "/api/v1/restaurants" }

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.map { |r| r["cheapest_price"] }).to eq([1900, 1901, 1902])
    expect(counts["MenuItem"]).to eq(0)
  end

  it "GET /restaurants/mine tampoco instancia platos" do
    admin = create(:admin)
    counts = instantiated_records do
      get "/api/v1/restaurants/mine", headers: { "Authorization" => "Bearer #{JsonWebToken.encode(admin.id)}" }
    end

    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.size).to eq(3)
    expect(counts["MenuItem"]).to eq(0)
  end
end
