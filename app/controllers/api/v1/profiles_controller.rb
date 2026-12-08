module Api
  module V1
    # Perfil del usuario autenticado (nombre, monto mensual de beca y contraseña).
    class ProfilesController < ApplicationController
      def show
        render json: UserSerializer.new(current_user).as_json
      end

      def update
        if current_user.update(profile_params)
          render json: UserSerializer.new(current_user).as_json
        else
          render_validation_errors(current_user)
        end
      end

      private

      def profile_params
        params.require(:profile).permit(:name, :monthly_allowance, :password)
      end
    end
  end
end
