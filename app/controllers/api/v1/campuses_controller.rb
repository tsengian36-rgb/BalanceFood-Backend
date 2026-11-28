module Api
  module V1
    class CampusesController < ApplicationController
      skip_before_action :authenticate_request!, only: %i[index show]
      before_action :set_campus, only: %i[show update destroy]

      def index
        authorize Campus
        campuses = Campus.order(:name)
        render json: CampusSerializer.collection(campuses, counts: Restaurant.group(:campus_id).count)
      end

      def show
        authorize @campus
        render json: CampusSerializer.new(@campus).as_json
      end

      def create
        campus = Campus.new(campus_params)
        authorize campus
        if campus.save
          render json: CampusSerializer.new(campus).as_json, status: :created
        else
          render_validation_errors(campus)
        end
      end

      def update
        authorize @campus
        if @campus.update(campus_params)
          render json: CampusSerializer.new(@campus).as_json
        else
          render_validation_errors(@campus)
        end
      end

      # No se elimina un campus que aún tiene locales (422 con el motivo).
      def destroy
        authorize @campus
        if @campus.destroy
          head :no_content
        else
          render_validation_errors(@campus)
        end
      end

      private

      def set_campus
        @campus = Campus.find(params[:id])
      end

      def campus_params
        params.require(:campus).permit(:name, :address, :latitude, :longitude)
      end
    end
  end
end
