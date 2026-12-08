require "swagger_helper"

RSpec.describe "Administración", type: :request do
  let(:admin) { create(:admin) }

  path "/api/v1/admin/users" do
    get "Lista usuarios (solo admin)" do
      tags "Administración"
      security [bearerAuth: []]
      produces "application/json"
      parameter name: :role, in: :query, type: :string, required: false, enum: %w[student merchant admin]

      response "200", "usuarios" do
        schema type: :array, items: { "$ref" => "#/components/schemas/user" }
        let(:Authorization) { "Bearer #{JsonWebToken.encode(admin.id)}" }
        run_test!
      end
      response "403", "solo administradores" do
        let(:Authorization) { "Bearer #{JsonWebToken.encode(create(:merchant).id)}" }
        run_test!
      end
    end
  end

  path "/api/v1/admin/users/{id}" do
    parameter name: :id, in: :path, type: :integer
    let(:id) { create(:student).id }

    patch "Cambia el rol de un usuario (solo admin)" do
      tags "Administración"
      security [bearerAuth: []]
      consumes "application/json"
      parameter name: :payload, in: :body, schema: {
        type: :object, properties: { user: { type: :object, properties: { role: { type: :string, enum: %w[student merchant admin] } } } }
      }
      let(:payload) { { user: { role: "merchant" } } }

      response "200", "rol actualizado" do
        let(:Authorization) { "Bearer #{JsonWebToken.encode(admin.id)}" }
        run_test!
      end
      response "403", "un administrador no puede cambiar su propio rol" do
        let(:id) { admin.id }
        let(:Authorization) { "Bearer #{JsonWebToken.encode(admin.id)}" }
        run_test!
      end
    end
  end
end
