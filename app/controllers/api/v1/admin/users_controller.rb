module Api
  module V1
    module Admin
      # Administración de usuarios: listar y cambiar el rol. Solo administradores.
      class UsersController < ApplicationController
        def index
          authorize User
          users = User.order(:name)
          users = users.where(role: params[:role]) if User.roles.key?(params[:role])
          render json: UserSerializer.collection(users)
        end

        def update
          user = User.find(params[:id])
          authorize user
          if user.update(role: params.require(:user).require(:role))
            render json: UserSerializer.new(user).as_json
          else
            render_validation_errors(user)
          end
        end
      end
    end
  end
end
