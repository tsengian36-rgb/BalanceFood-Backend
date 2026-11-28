require "rails_helper"

# Matriz de permisos verificada en la API (no solo ocultando botones en la interfaz).
RSpec.describe "Autorización por rol y por propiedad", type: :request do
  let(:student) { create(:student) }
  let(:owner) { create(:merchant) }
  let(:other_merchant) { create(:merchant) }
  let(:admin) { create(:admin) }
  let(:campus) { create(:campus) }
  let!(:restaurant) { create(:restaurant, campus: campus, owner: owner) }

  describe "PATCH /api/v1/restaurants/:id (restricción por propiedad)" do
    let(:body) { { restaurant: { description: "Nueva descripción" } }.to_json }

    it "200 para el comercio dueño" do
      patch "/api/v1/restaurants/#{restaurant.id}", params: body, headers: auth_headers(owner)
      expect(response).to have_http_status(:ok)
      expect(json["description"]).to eq("Nueva descripción")
    end

    it "200 para el administrador" do
      patch "/api/v1/restaurants/#{restaurant.id}", params: body, headers: auth_headers(admin)
      expect(response).to have_http_status(:ok)
    end

    it "403 para un comercio que no es dueño" do
      patch "/api/v1/restaurants/#{restaurant.id}", params: body, headers: auth_headers(other_merchant)
      expect(response).to have_http_status(:forbidden)
      expect(json).to include("code" => "forbidden")
      expect(restaurant.reload.description).not_to eq("Nueva descripción")
    end

    it "403 para un estudiante" do
      patch "/api/v1/restaurants/#{restaurant.id}", params: body, headers: auth_headers(student)
      expect(response).to have_http_status(:forbidden)
    end

    it "401 sin sesión" do
      patch "/api/v1/restaurants/#{restaurant.id}", params: body, headers: json_headers
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "POST /api/v1/restaurants (restricción por rol)" do
    let(:body) { { restaurant: { name: "Nuevo local", campus_id: campus.id } }.to_json }

    it "201 para un comercio, que queda como dueño" do
      post "/api/v1/restaurants", params: body, headers: auth_headers(owner)
      expect(response).to have_http_status(:created)
      expect(json["owner_id"]).to eq(owner.id)
      expect(json["permissions"]).to include("update" => true, "destroy" => true)
    end

    it "403 para un estudiante" do
      post "/api/v1/restaurants", params: body, headers: auth_headers(student)
      expect(response).to have_http_status(:forbidden)
    end

    it "ignora owner_id si no lo envía un administrador" do
      post "/api/v1/restaurants", params: { restaurant: { name: "Otro", campus_id: campus.id, owner_id: other_merchant.id } }.to_json,
                                  headers: auth_headers(owner)
      expect(json["owner_id"]).to eq(owner.id)
    end
  end

  describe "DELETE /api/v1/restaurants/:id" do
    it "204 para el dueño" do
      delete "/api/v1/restaurants/#{restaurant.id}", headers: auth_headers(owner)
      expect(response).to have_http_status(:no_content)
      expect(Restaurant.exists?(restaurant.id)).to be(false)
    end

    it "403 para otro comercio" do
      delete "/api/v1/restaurants/#{restaurant.id}", headers: auth_headers(other_merchant)
      expect(response).to have_http_status(:forbidden)
      expect(Restaurant.exists?(restaurant.id)).to be(true)
    end
  end

  describe "POST /api/v1/campuses (solo administrador)" do
    let(:body) { { campus: { name: "Campus Providencia" } }.to_json }

    it "201 para el administrador" do
      post "/api/v1/campuses", params: body, headers: auth_headers(admin)
      expect(response).to have_http_status(:created)
    end

    it "403 para un comercio" do
      post "/api/v1/campuses", params: body, headers: auth_headers(owner)
      expect(response).to have_http_status(:forbidden)
    end

    it "401 sin sesión" do
      post "/api/v1/campuses", params: body, headers: json_headers
      expect(response).to have_http_status(:unauthorized)
    end

    it "422 si el campus aún tiene locales al eliminarlo" do
      delete "/api/v1/campuses/#{campus.id}", headers: auth_headers(admin)
      expect(response).to have_http_status(422)
      expect(json["details"]["base"].first).to include("locales")
    end
  end

  describe "Carta de un local (platos)" do
    let(:body) { { menu_item: { restaurant_id: restaurant.id, name: "Menú del día", price: 3200 } }.to_json }

    it "201 para el dueño del local" do
      post "/api/v1/menu_items", params: body, headers: auth_headers(owner)
      expect(response).to have_http_status(:created)
    end

    it "403 para otro comercio" do
      post "/api/v1/menu_items", params: body, headers: auth_headers(other_merchant)
      expect(response).to have_http_status(:forbidden)
    end

    it "no permite mover un plato a un local ajeno" do
      item = create(:menu_item, restaurant: restaurant)
      foreign = create(:restaurant, owner: other_merchant)
      patch "/api/v1/menu_items/#{item.id}", params: { menu_item: { restaurant_id: foreign.id } }.to_json,
                                             headers: auth_headers(owner)
      expect(item.reload.restaurant_id).to eq(restaurant.id)
    end
  end

  describe "Gastos (solo el dueño)" do
    let!(:expense) { create(:expense, user: student) }
    let(:body) { { expense: { amount: 1 } }.to_json }

    it "200 al editar un gasto propio" do
      patch "/api/v1/expenses/#{expense.id}", params: body, headers: auth_headers(student)
      expect(response).to have_http_status(:ok)
    end

    it "403 al editar un gasto ajeno" do
      patch "/api/v1/expenses/#{expense.id}", params: body, headers: auth_headers(create(:student))
      expect(response).to have_http_status(:forbidden)
    end

    it "el listado solo incluye los gastos propios" do
      create(:expense, user: create(:student))
      get "/api/v1/expenses", headers: auth_headers(student)
      expect(json.map { |e| e["id"] }).to eq([expense.id])
    end

    it "401 sin sesión" do
      get "/api/v1/expenses"
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "Administración de usuarios" do
    it "200 para el administrador" do
      get "/api/v1/admin/users", headers: auth_headers(admin)
      expect(response).to have_http_status(:ok)
    end

    it "403 para un estudiante" do
      get "/api/v1/admin/users", headers: auth_headers(student)
      expect(response).to have_http_status(:forbidden)
    end

    it "el administrador cambia el rol de un usuario" do
      patch "/api/v1/admin/users/#{student.id}", params: { user: { role: "merchant" } }.to_json, headers: auth_headers(admin)
      expect(response).to have_http_status(:ok)
      expect(student.reload).to be_merchant
    end

    it "422 con un rol inválido" do
      patch "/api/v1/admin/users/#{student.id}", params: { user: { role: "dios" } }.to_json, headers: auth_headers(admin)
      expect(response).to have_http_status(422)
    end
  end

  describe "Catálogo público" do
    it "200 sin sesión y sin permisos de edición" do
      get "/api/v1/restaurants"
      expect(response).to have_http_status(:ok)
      expect(json.first["permissions"]).to eq("update" => false, "destroy" => false, "manage_menu" => false)
    end

    it "un token vencido se trata como visitante, no rompe el catálogo" do
      expired = JsonWebToken.encode(student.id, expires_at: 1.hour.ago)
      get "/api/v1/restaurants", headers: { "Authorization" => "Bearer #{expired}" }
      expect(response).to have_http_status(:ok)
    end
  end
end
