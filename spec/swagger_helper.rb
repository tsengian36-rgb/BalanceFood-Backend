require "rails_helper"

RSpec.configure do |config|
  config.openapi_root = Rails.root.join("swagger").to_s

  error_schema = {
    type: :object,
    properties: {
      error: { type: :string, example: "No tienes permisos para realizar esta acción" },
      code: { type: :string, enum: %w[unauthorized forbidden not_found invalid bad_request invalid_credentials rate_limited] },
      details: { type: :object, additionalProperties: { type: :array, items: { type: :string } } },
      messages: { type: :array, items: { type: :string } }
    },
    required: %w[error code]
  }

  config.openapi_specs = {
    "v1/swagger.yaml" => {
      openapi: "3.0.1",
      info: {
        title: "BalanceFood API",
        version: "v1",
        description: <<~MD
          API REST de BalanceFood (Rails 7.1 + PostgreSQL). Autenticación con JWT en `Authorization: Bearer <token>`.

          **Roles**: `student` (estudiante), `merchant` (comercio) y `admin` (administrador).

          | Acción | Admin | Comercio | Estudiante | Sin sesión |
          |---|---|---|---|---|
          | Ver campus, locales y platos | Sí | Sí | Sí | Sí |
          | Crear/editar/eliminar campus | Sí | No (403) | No (403) | 401 |
          | Crear local | Sí | Sí (queda como dueño) | No (403) | 401 |
          | Editar/eliminar local y su carta | Todos | Solo los propios | No (403) | 401 |
          | Registrar y editar gastos | Solo los propios | Solo los propios | Solo los propios | 401 |
          | Administrar usuarios y roles | Sí | No (403) | No (403) | 401 |
        MD
      },
      paths: {},
      servers: [
        { url: "https://apisecondfood.frubilarz.cl", description: "Producción (servidor del curso)" },
        { url: "http://localhost:3000", description: "Desarrollo local" }
      ],
      components: {
        securitySchemes: {
          bearerAuth: { type: :http, scheme: :bearer, bearerFormat: "JWT" }
        },
        schemas: {
          error: error_schema,
          user: {
            type: :object,
            properties: {
              id: { type: :integer }, name: { type: :string }, email: { type: :string },
              role: { type: :string, enum: %w[student merchant admin] },
              monthly_allowance: { type: :integer }, balance: { type: :integer }
            },
            required: %w[id name email role]
          },
          session: {
            type: :object,
            properties: { token: { type: :string }, expires_at: { type: :string }, user: { "$ref" => "#/components/schemas/user" } },
            required: %w[token user]
          },
          campus: {
            type: :object,
            properties: { id: { type: :integer }, name: { type: :string }, address: { type: :string, nullable: true },
                          latitude: { type: :number, nullable: true }, longitude: { type: :number, nullable: true } },
            required: %w[id name]
          },
          permissions: {
            type: :object,
            properties: { update: { type: :boolean }, destroy: { type: :boolean }, manage_menu: { type: :boolean } }
          },
          restaurant: {
            type: :object,
            properties: {
              id: { type: :integer }, name: { type: :string }, category: { type: :string, nullable: true },
              address: { type: :string, nullable: true }, description: { type: :string, nullable: true },
              latitude: { type: :number, nullable: true }, longitude: { type: :number, nullable: true },
              campus: { type: :object, properties: { id: { type: :integer }, name: { type: :string } } },
              owner_id: { type: :integer, nullable: true },
              distance_km: { type: :number, description: "Solo si se envían lat y lng" },
              permissions: { "$ref" => "#/components/schemas/permissions" }
            },
            required: %w[id name campus permissions]
          },
          menu_item: {
            type: :object,
            properties: {
              id: { type: :integer }, name: { type: :string }, description: { type: :string, nullable: true },
              price: { type: :integer }, category: { type: :string, nullable: true }, available: { type: :boolean },
              restaurant_id: { type: :integer }, restaurant_name: { type: :string }
            },
            required: %w[id name price restaurant_id]
          },
          expense: {
            type: :object,
            properties: {
              id: { type: :integer }, description: { type: :string }, amount: { type: :integer },
              spent_on: { type: :string, format: :date }, menu_item_id: { type: :integer, nullable: true }
            },
            required: %w[id description amount spent_on]
          }
        }
      }
    }
  }

  config.openapi_format = :yaml
end
