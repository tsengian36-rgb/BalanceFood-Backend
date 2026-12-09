require "rails_helper"

# Checklist de seguridad (docs/SEGURIDAD.md, punto 6): ningún endpoint sensible responde sin un
# token válido. Se prueba sin token, con un token vencido, con uno revocado y con uno mal firmado.
RSpec.describe "Endpoints protegidos", type: :request do
  let(:student) { create(:user) }
  let(:restaurant) { create(:restaurant) }
  let(:menu_item) { create(:menu_item, restaurant: restaurant) }
  let(:expense) { create(:expense, user: student) }

  SENSITIVE = [
    [:get, "/api/v1/auth/me"],
    [:delete, "/api/v1/auth/logout"],
    [:get, "/api/v1/profile"],
    [:patch, "/api/v1/profile"],
    [:get, "/api/v1/summary"],
    [:get, "/api/v1/recommendations"],
    [:get, "/api/v1/expenses"],
    [:post, "/api/v1/expenses"],
    [:get, "/api/v1/expenses/:expense"],
    [:patch, "/api/v1/expenses/:expense"],
    [:delete, "/api/v1/expenses/:expense"],
    [:get, "/api/v1/restaurants/mine"],
    [:post, "/api/v1/restaurants"],
    [:patch, "/api/v1/restaurants/:restaurant"],
    [:delete, "/api/v1/restaurants/:restaurant"],
    [:post, "/api/v1/menu_items"],
    [:patch, "/api/v1/menu_items/:menu_item"],
    [:delete, "/api/v1/menu_items/:menu_item"],
    [:post, "/api/v1/campuses"],
    [:patch, "/api/v1/campuses/:campus"],
    [:delete, "/api/v1/campuses/:campus"],
    [:get, "/api/v1/admin/users"],
    [:patch, "/api/v1/admin/users/:user"]
  ].freeze

  def resolve(path)
    path.sub(":expense", expense.id.to_s).sub(":restaurant", restaurant.id.to_s)
        .sub(":menu_item", menu_item.id.to_s).sub(":campus", restaurant.campus_id.to_s)
        .sub(":user", student.id.to_s)
  end

  def revoked_token
    token = JsonWebToken.encode(student.id)
    RevokedToken.create!(jti: JsonWebToken.decode(token)[:jti], expires_at: 1.day.from_now)
    token
  end

  {
    "sin token" => -> { nil },
    "con un token vencido" => -> { JsonWebToken.encode(student.id, expires_at: 1.minute.ago) },
    "con un token revocado (logout)" => -> { revoked_token },
    "con un token mal firmado" => -> { JWT.encode({ user_id: student.id, exp: 1.hour.from_now.to_i }, "otra-clave", "HS256") }
  }.each do |caso, token_for|
    it "todos los endpoints sensibles responden 401 #{caso}" do
      token = instance_exec(&token_for)
      headers = token ? { "Authorization" => "Bearer #{token}" } : {}
      statuses = SENSITIVE.to_h do |verb, path|
        public_send(verb, resolve(path), headers: headers)
        ["#{verb.upcase} #{path}", response.status]
      end
      expect(statuses.values.uniq).to eq([401]), "No responden 401: #{statuses.reject { |_, s| s == 401 }}"
    end
  end
end
