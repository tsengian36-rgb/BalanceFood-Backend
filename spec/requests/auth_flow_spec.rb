require "rails_helper"

RSpec.describe "Flujo de autenticación", type: :request do
  it "registro -> me -> logout -> el mismo token queda revocado (401)" do
    post "/api/v1/auth/signup", params: { user: { name: "Camila", email: "camila@utem.cl", password: "Password123",
                                                  monthly_allowance: 47_000 } }.to_json, headers: json_headers
    expect(response).to have_http_status(:created)
    headers = json_headers.merge("Authorization" => "Bearer #{json['token']}")
    expect(json["user"]).not_to have_key("password_digest")

    get "/api/v1/auth/me", headers: headers
    expect(json).to include("email" => "camila@utem.cl", "role" => "student", "balance" => 47_000)

    delete "/api/v1/auth/logout", headers: headers
    expect(response).to have_http_status(:no_content)

    get "/api/v1/auth/me", headers: headers
    expect(response).to have_http_status(:unauthorized)
  end

  it "permite registrarse como comercio pero nunca como administrador" do
    post "/api/v1/auth/signup", params: { user: { name: "Local", email: "local@x.cl", password: "Password123", role: "merchant" } }.to_json,
                                headers: json_headers
    expect(json["user"]["role"]).to eq("merchant")

    post "/api/v1/auth/signup", params: { user: { name: "Intruso", email: "intruso@x.cl", password: "Password123", role: "admin" } }.to_json,
                                headers: json_headers
    expect(json["user"]["role"]).to eq("student")
  end

  it "422 con errores por campo" do
    post "/api/v1/auth/signup", params: { user: { name: "", email: "no-es-correo", password: "123" } }.to_json, headers: json_headers
    expect(response).to have_http_status(422)
    expect(json["details"].keys).to include("name", "email", "password")
  end

  it "401 con un token vencido" do
    token = JsonWebToken.encode(create(:user).id, expires_at: 1.minute.ago)
    get "/api/v1/auth/me", headers: { "Authorization" => "Bearer #{token}" }
    expect(response).to have_http_status(:unauthorized)
  end

  it "PATCH /profile actualiza el monto mensual de la beca" do
    user = create(:user, monthly_allowance: 10_000)
    patch "/api/v1/profile", params: { profile: { monthly_allowance: 47_000 } }.to_json, headers: auth_headers(user)
    expect(json["monthly_allowance"]).to eq(47_000)
  end
end
