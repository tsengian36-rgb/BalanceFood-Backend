require "swagger_helper"

RSpec.describe "Auth", type: :request do
  path "/api/v1/auth/signup" do
    post "Crea una cuenta (rol estudiante o comercio)" do
      tags "Autenticación"
      consumes "application/json"
      produces "application/json"
      parameter name: :payload, in: :body, schema: {
        type: :object,
        properties: {
          user: {
            type: :object,
            properties: {
              name: { type: :string }, email: { type: :string }, password: { type: :string, minLength: 8 },
              monthly_allowance: { type: :integer, example: 47_000 },
              role: { type: :string, enum: %w[student merchant], description: "admin se ignora y queda como student" }
            },
            required: %w[name email password]
          }
        }
      }

      response "201", "cuenta creada" do
        schema "$ref" => "#/components/schemas/session"
        let(:payload) { { user: { name: "Camila", email: "camila@utem.cl", password: "Password123", monthly_allowance: 47_000 } } }
        run_test!
      end

      response "422", "datos inválidos (errores por campo)" do
        schema "$ref" => "#/components/schemas/error"
        let(:payload) { { user: { name: "", email: "no-es-correo", password: "123" } } }
        run_test!
      end
    end
  end

  path "/api/v1/auth/login" do
    post "Inicia sesión y entrega un JWT (24 h)" do
      tags "Autenticación"
      consumes "application/json"
      produces "application/json"
      parameter name: :credentials, in: :body, schema: {
        type: :object, properties: { email: { type: :string }, password: { type: :string } }, required: %w[email password]
      }

      response "200", "token entregado" do
        schema "$ref" => "#/components/schemas/session"
        before { create(:user, email: "demo@balancefood.cl") }
        let(:credentials) { { email: "demo@balancefood.cl", password: "Password123" } }
        run_test!
      end

      response "401", "credenciales incorrectas" do
        schema "$ref" => "#/components/schemas/error"
        let(:credentials) { { email: "nadie@balancefood.cl", password: "x" } }
        run_test!
      end
    end
  end

  path "/api/v1/auth/logout" do
    delete "Cierra sesión y revoca el token" do
      tags "Autenticación"
      security [bearerAuth: []]

      response "204", "sesión cerrada" do
        let(:Authorization) { "Bearer #{JsonWebToken.encode(create(:user).id)}" }
        run_test!
      end

      response "401", "sin token" do
        let(:Authorization) { "" }
        run_test!
      end
    end
  end

  path "/api/v1/auth/me" do
    get "Usuario autenticado (incluye rol y saldo del mes)" do
      tags "Autenticación"
      security [bearerAuth: []]
      produces "application/json"

      response "200", "usuario actual" do
        schema "$ref" => "#/components/schemas/user"
        let(:Authorization) { "Bearer #{JsonWebToken.encode(create(:merchant).id)}" }
        run_test!
      end
    end
  end

  path "/api/v1/profile" do
    patch "Actualiza nombre, monto mensual de la beca o contraseña" do
      tags "Autenticación"
      security [bearerAuth: []]
      consumes "application/json"
      produces "application/json"
      parameter name: :payload, in: :body, schema: {
        type: :object,
        properties: { profile: { type: :object, properties: { name: { type: :string }, monthly_allowance: { type: :integer }, password: { type: :string } } } }
      }

      response "200", "perfil actualizado" do
        schema "$ref" => "#/components/schemas/user"
        let(:Authorization) { "Bearer #{JsonWebToken.encode(create(:user).id)}" }
        let(:payload) { { profile: { monthly_allowance: 50_000 } } }
        run_test!
      end
    end
  end
end
