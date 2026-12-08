module AuthHelpers
  def auth_headers(user)
    { "Authorization" => "Bearer #{JsonWebToken.encode(user.id)}", "Content-Type" => "application/json" }
  end

  def json_headers
    { "Content-Type" => "application/json" }
  end

  def json
    JSON.parse(response.body)
  end
end
