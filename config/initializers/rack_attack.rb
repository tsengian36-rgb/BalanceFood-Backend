# Rate limiting: protege login y registro contra fuerza bruta.
# En test se desactiva (salvo que un spec lo habilite explícitamente).
#
# req.ip es la IP real del cliente: Rack la toma de X-Forwarded-For cuando la petición llega
# desde el proxy inverso del servidor (IP privada de confianza).
# Los límites por IP son holgados porque muchas personas pueden compartir una IP pública
# (Wi‑Fi de la universidad, datos móviles con NAT); el freno fuerte contra fuerza bruta es por correo.
class Rack::Attack
  Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new
  Rack::Attack.enabled = !Rails.env.test?

  throttle("auth/login por IP", limit: 30, period: 60) do |req|
    req.ip if req.post? && req.path == "/api/v1/auth/login"
  end

  throttle("auth/login por correo", limit: 5, period: 60) do |req|
    if req.post? && req.path == "/api/v1/auth/login"
      body = req.body.read
      req.body.rewind
      JSON.parse(body)["email"].to_s.downcase.presence rescue nil
    end
  end

  throttle("auth/signup por IP", limit: 15, period: 300) do |req|
    req.ip if req.post? && req.path == "/api/v1/auth/signup"
  end

  throttle("api por IP", limit: 1500, period: 300) do |req|
    req.ip if req.path.start_with?("/api/")
  end

  self.throttled_responder = lambda do |_req|
    [429, { "Content-Type" => "application/json" },
     [{ error: "Demasiados intentos. Espera un minuto e inténtalo de nuevo.", code: "rate_limited" }.to_json]]
  end
end
