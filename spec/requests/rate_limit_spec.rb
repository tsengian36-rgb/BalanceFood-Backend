require "rails_helper"

# Rack::Attack está desactivado en test; aquí se activa para comprobar los límites.
RSpec.describe "Rate limiting (Rack::Attack)", type: :request do
  let(:headers) { { "CONTENT_TYPE" => "application/json" } }

  before do
    Rack::Attack.enabled = true
    Rack::Attack.cache.store.clear
  end

  after { Rack::Attack.enabled = false }

  def login(email, ip:)
    post "/api/v1/auth/login",
         params: { email: email, password: "incorrecta" }.to_json,
         headers: headers.merge("REMOTE_ADDR" => ip)
  end

  it "bloquea el sexto intento de login seguido sobre el mismo correo con 429 y mensaje en JSON" do
    5.times { |i| login("victima@utem.cl", ip: "200.0.0.#{i + 1}") }
    expect(response).to have_http_status(:unauthorized)

    login("victima@utem.cl", ip: "200.0.0.99")
    expect(response).to have_http_status(:too_many_requests)
    expect(response.parsed_body).to include("code" => "rate_limited")
    expect(response.parsed_body["error"]).to match(/Demasiados intentos/)
  end

  it "no bloquea a otras cuentas que comparten la misma IP (Wi‑Fi de la universidad)" do
    20.times { |i| login("estudiante#{i}@utem.cl", ip: "146.83.1.1") }
    expect(response).to have_http_status(:unauthorized)
  end

  it "cuenta por IP real cuando la petición viene del proxy inverso (X-Forwarded-For)" do
    via_proxy = ->(email, client_ip) do
      post "/api/v1/auth/login",
           params: { email: email, password: "incorrecta" }.to_json,
           headers: headers.merge("REMOTE_ADDR" => "172.17.0.1", "HTTP_X_FORWARDED_FOR" => client_ip)
    end

    30.times { |i| via_proxy.call("intento#{i}@utem.cl", "190.1.1.1") }
    expect(response).to have_http_status(:unauthorized)

    via_proxy.call("uno-mas@utem.cl", "190.1.1.1")
    expect(response).to have_http_status(:too_many_requests)

    via_proxy.call("otra-persona@utem.cl", "190.5.5.5")
    expect(response).to have_http_status(:unauthorized)
  end
end
