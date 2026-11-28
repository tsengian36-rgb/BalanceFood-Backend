class ApplicationController < ActionController::API
  include Pundit::Authorization

  before_action :authenticate_request!

  rescue_from ActiveRecord::RecordNotFound, with: :not_found
  rescue_from ActionController::ParameterMissing, with: :bad_request
  rescue_from Pundit::NotAuthorizedError, with: :forbidden

  attr_reader :current_user

  private

  # Exige un JWT válido (firma, expiración y no revocado). Responde 401 si falta o es inválido.
  def authenticate_request!
    authenticate_with_token(required: true)
  end

  # Para endpoints públicos: identifica al usuario si envía token, pero no lo exige.
  def authenticate_if_token_present
    authenticate_with_token(required: false)
  end

  # En modo opcional, un token ausente, vencido o revocado se trata como visitante anónimo.
  def authenticate_with_token(required:)
    token = request.headers["Authorization"].to_s[/\ABearer (.+)\z/, 1]
    return (required ? unauthorized("Debes iniciar sesión") : nil) if token.blank?

    payload = JsonWebToken.decode(token)
    if RevokedToken.exists?(jti: payload[:jti])
      return required ? unauthorized("La sesión fue cerrada") : nil
    end

    @token_payload = payload
    @current_user = User.find(payload[:user_id])
  rescue JWT::DecodeError, ActiveRecord::RecordNotFound
    required ? unauthorized("Sesión inválida o expirada") : nil
  end

  def unauthorized(message)
    render json: { error: message, code: "unauthorized" }, status: :unauthorized
  end

  def forbidden(_exception = nil)
    render json: { error: "No tienes permisos para realizar esta acción", code: "forbidden" }, status: :forbidden
  end

  def not_found(_exception = nil)
    render json: { error: "Recurso no encontrado", code: "not_found" }, status: :not_found
  end

  def bad_request(exception)
    render json: { error: "Falta el parámetro requerido: #{exception.param}", code: "bad_request" }, status: :bad_request
  end

  # 422 con los errores agrupados por campo, para mostrarlos junto a cada input.
  def render_validation_errors(record)
    render json: { error: "Revisa los datos ingresados", code: "invalid",
                   details: record.errors.to_hash, messages: record.errors.full_messages },
           status: 422
  end
end
