module Api
  module V1
    class AuthController < ApplicationController
      skip_before_action :authenticate_request!, only: %i[signup login]

      # POST /api/v1/auth/signup — el rol solo puede ser estudiante o comercio.
      def signup
        user = User.new(signup_params)
        if user.save
          render json: session_payload(user), status: :created
        else
          render_validation_errors(user)
        end
      end

      # POST /api/v1/auth/login
      def login
        user = User.find_by(email: params[:email].to_s.strip.downcase)
        if user&.authenticate(params[:password].to_s)
          render json: session_payload(user)
        else
          render json: { error: "Correo o contraseña incorrectos", code: "invalid_credentials" }, status: :unauthorized
        end
      end

      # DELETE /api/v1/auth/logout — revoca el jti: el token deja de servir aunque no haya expirado.
      def logout
        RevokedToken.find_or_create_by!(jti: @token_payload[:jti]) do |t|
          t.expires_at = Time.zone.at(@token_payload[:exp])
        end
        head :no_content
      end

      # GET /api/v1/auth/me
      def me
        render json: UserSerializer.new(current_user).as_json
      end

      private

      # El rol no se asigna en masa: solo se aceptan los autoasignables (estudiante o comercio).
      def signup_params
        role = params.dig(:user, :role).to_s
        params.require(:user).permit(:name, :email, :password, :monthly_allowance)
              .merge(role: User::SELF_ASSIGNABLE_ROLES.include?(role) ? role : "student")
      end

      def session_payload(user)
        token = JsonWebToken.encode(user.id)
        { token: token, expires_at: Time.zone.at(JsonWebToken.decode(token)[:exp]).iso8601,
          user: UserSerializer.new(user).as_json }
      end
    end
  end
end
