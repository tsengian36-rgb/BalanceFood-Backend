require "swagger_helper"

RSpec.describe "Catálogo", type: :request do
  let(:owner) { create(:merchant) }
  let(:campus) { create(:campus) }
  let!(:restaurant_record) { create(:restaurant, campus: campus, owner: owner, latitude: -33.4668, longitude: -70.5979) }
  let(:token_for) { ->(user) { "Bearer #{JsonWebToken.encode(user.id)}" } }

  path "/api/v1/campuses" do
    get "Lista los campus (público)" do
      tags "Campus"
      produces "application/json"
      response "200", "campus" do
        schema type: :array, items: { "$ref" => "#/components/schemas/campus" }
        run_test!
      end
    end

    post "Crea un campus (solo admin)" do
      tags "Campus"
      security [bearerAuth: []]
      consumes "application/json"
      produces "application/json"
      parameter name: :payload, in: :body, schema: {
        type: :object,
        properties: { campus: { type: :object, properties: { name: { type: :string }, address: { type: :string },
                                                             latitude: { type: :number }, longitude: { type: :number } },
                                required: %w[name] } }
      }
      let(:payload) { { campus: { name: "Campus Providencia" } } }

      response "201", "creado por un administrador" do
        schema "$ref" => "#/components/schemas/campus"
        let(:Authorization) { token_for.call(create(:admin)) }
        run_test!
      end

      response "403", "un estudiante o comercio no puede crear campus" do
        schema "$ref" => "#/components/schemas/error"
        let(:Authorization) { token_for.call(create(:student)) }
        run_test!
      end

      response "401", "sin sesión" do
        let(:Authorization) { "" }
        run_test!
      end
    end
  end

  path "/api/v1/campuses/{id}" do
    parameter name: :id, in: :path, type: :integer
    let(:id) { create(:campus).id }

    patch "Edita un campus (solo admin)" do
      tags "Campus"
      security [bearerAuth: []]
      consumes "application/json"
      parameter name: :payload, in: :body, schema: { type: :object, properties: { campus: { type: :object } } }
      let(:payload) { { campus: { address: "Nueva dirección" } } }
      response "200", "editado" do
        let(:Authorization) { token_for.call(create(:admin)) }
        run_test!
      end
    end

    delete "Elimina un campus sin locales (solo admin)" do
      tags "Campus"
      security [bearerAuth: []]
      response "204", "eliminado" do
        let(:Authorization) { token_for.call(create(:admin)) }
        run_test!
      end
      response "422", "tiene locales asociados" do
        let(:id) { campus.id }
        let(:Authorization) { token_for.call(create(:admin)) }
        run_test!
      end
    end
  end

  path "/api/v1/restaurants" do
    get "Lista locales (público). Con lat/lng ordena por cercanía" do
      tags "Locales"
      produces "application/json"
      parameter name: :campus_id, in: :query, type: :integer, required: false
      parameter name: :category, in: :query, type: :string, required: false
      parameter name: :q, in: :query, type: :string, required: false, description: "Busca por nombre"
      parameter name: :lat, in: :query, type: :number, required: false
      parameter name: :lng, in: :query, type: :number, required: false

      response "200", "listado con distancia" do
        schema type: :array, items: { "$ref" => "#/components/schemas/restaurant" }
        let(:lat) { -33.4665 }
        let(:lng) { -70.5982 }
        run_test! { |response| expect(JSON.parse(response.body).first["distance_km"]).to be < 1 }
      end
    end

    post "Crea un local (comercio o admin)" do
      tags "Locales"
      security [bearerAuth: []]
      consumes "application/json"
      produces "application/json"
      parameter name: :payload, in: :body, schema: {
        type: :object,
        properties: {
          restaurant: {
            type: :object,
            properties: { name: { type: :string }, campus_id: { type: :integer }, category: { type: :string },
                          address: { type: :string }, description: { type: :string },
                          latitude: { type: :number }, longitude: { type: :number },
                          owner_id: { type: :integer, description: "Solo lo considera un administrador" } },
            required: %w[name campus_id]
          }
        }
      }

      response "201", "local creado; el comercio queda como dueño" do
        schema "$ref" => "#/components/schemas/restaurant"
        let(:Authorization) { token_for.call(owner) }
        let(:payload) { { restaurant: { name: "Food truck", campus_id: campus.id } } }
        run_test!
      end

      response "403", "un estudiante no puede crear locales" do
        let(:Authorization) { token_for.call(create(:student)) }
        let(:payload) { { restaurant: { name: "Food truck", campus_id: campus.id } } }
        run_test!
      end

      response "422", "nombre vacío" do
        schema "$ref" => "#/components/schemas/error"
        let(:Authorization) { token_for.call(owner) }
        let(:payload) { { restaurant: { name: "", campus_id: campus.id } } }
        run_test!
      end
    end
  end

  path "/api/v1/restaurants/mine" do
    get "Locales que el usuario puede administrar" do
      tags "Locales"
      security [bearerAuth: []]
      produces "application/json"
      response "200", "locales propios del comercio" do
        let(:Authorization) { token_for.call(owner) }
        run_test! { |response| expect(JSON.parse(response.body).size).to eq(1) }
      end
      response "403", "un estudiante no administra locales" do
        let(:Authorization) { token_for.call(create(:student)) }
        run_test!
      end
    end
  end

  path "/api/v1/restaurants/{id}" do
    parameter name: :id, in: :path, type: :integer
    let(:id) { restaurant_record.id }

    get "Detalle del local con su carta (público)" do
      tags "Locales"
      produces "application/json"
      response "200", "local encontrado" do
        schema "$ref" => "#/components/schemas/restaurant"
        run_test!
      end
      response "404", "no existe" do
        schema "$ref" => "#/components/schemas/error"
        let(:id) { 0 }
        run_test!
      end
    end

    patch "Edita un local (dueño o admin)" do
      tags "Locales"
      security [bearerAuth: []]
      consumes "application/json"
      parameter name: :payload, in: :body, schema: { type: :object, properties: { restaurant: { type: :object } } }
      let(:payload) { { restaurant: { description: "Ahora con menú vegano" } } }

      response "200", "editado por su dueño" do
        let(:Authorization) { token_for.call(owner) }
        run_test!
      end
      response "403", "otro comercio no puede editarlo" do
        let(:Authorization) { token_for.call(create(:merchant)) }
        run_test!
      end
    end

    delete "Elimina un local y su carta (dueño o admin)" do
      tags "Locales"
      security [bearerAuth: []]
      response "204", "eliminado por el administrador" do
        let(:Authorization) { token_for.call(create(:admin)) }
        run_test!
      end
      response "403", "un estudiante no puede eliminar" do
        let(:Authorization) { token_for.call(create(:student)) }
        run_test!
      end
    end
  end

  path "/api/v1/menu_items" do
    get "Lista platos (público)" do
      tags "Platos"
      produces "application/json"
      parameter name: :restaurant_id, in: :query, type: :integer, required: false
      parameter name: :campus_id, in: :query, type: :integer, required: false
      parameter name: :max_price, in: :query, type: :integer, required: false
      response "200", "platos" do
        schema type: :array, items: { "$ref" => "#/components/schemas/menu_item" }
        run_test!
      end
    end

    post "Agrega un plato a la carta (dueño del local o admin)" do
      tags "Platos"
      security [bearerAuth: []]
      consumes "application/json"
      produces "application/json"
      parameter name: :payload, in: :body, schema: {
        type: :object,
        properties: { menu_item: { type: :object, properties: { restaurant_id: { type: :integer }, name: { type: :string },
                                                                 price: { type: :integer }, category: { type: :string },
                                                                 description: { type: :string }, available: { type: :boolean } },
                                   required: %w[restaurant_id name price] } }
      }
      let(:payload) { { menu_item: { restaurant_id: restaurant_record.id, name: "Menú del día", price: 3200 } } }

      response "201", "plato creado" do
        schema "$ref" => "#/components/schemas/menu_item"
        let(:Authorization) { token_for.call(owner) }
        run_test!
      end
      response "403", "otro comercio no puede modificar esta carta" do
        let(:Authorization) { token_for.call(create(:merchant)) }
        run_test!
      end
      response "422", "precio inválido" do
        let(:Authorization) { token_for.call(owner) }
        let(:payload) { { menu_item: { restaurant_id: restaurant_record.id, name: "Gratis", price: 0 } } }
        run_test!
      end
    end
  end

  path "/api/v1/menu_items/{id}" do
    parameter name: :id, in: :path, type: :integer
    let(:id) { create(:menu_item, restaurant: restaurant_record).id }

    patch "Edita un plato" do
      tags "Platos"
      security [bearerAuth: []]
      consumes "application/json"
      parameter name: :payload, in: :body, schema: { type: :object, properties: { menu_item: { type: :object } } }
      let(:payload) { { menu_item: { price: 3400, available: false } } }
      response "200", "editado" do
        let(:Authorization) { token_for.call(owner) }
        run_test!
      end
    end

    delete "Elimina un plato" do
      tags "Platos"
      security [bearerAuth: []]
      response "204", "eliminado" do
        let(:Authorization) { token_for.call(owner) }
        run_test!
      end
    end
  end
end
