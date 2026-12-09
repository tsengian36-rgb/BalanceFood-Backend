module Api
  module V1
    class RestaurantsController < ApplicationController
      skip_before_action :authenticate_request!, only: %i[index show]
      before_action :authenticate_if_token_present, only: %i[index show]
      before_action :set_restaurant, only: %i[show update destroy]

      # GET /api/v1/restaurants?campus_id=&category=&q=&lat=&lng=
      # Con lat/lng ordena por cercanía e incluye distance_km (usado por la app móvil).
      def index
        authorize Restaurant
        restaurants = RestaurantsQuery.new(catalog_filters).call
        render json: RestaurantSerializer.collection(restaurants, viewer: current_user)
      end

      # GET /api/v1/restaurants/mine — locales que el usuario puede administrar.
      def mine
        authorize Restaurant
        restaurants = RestaurantsQuery.new(scope: policy_scope(Restaurant)).call
        render json: RestaurantSerializer.collection(restaurants, viewer: current_user)
      end

      def show
        authorize @restaurant
        render json: RestaurantSerializer.new(@restaurant, viewer: current_user, with_menu: true).as_json
      end

      def create
        restaurant = Restaurant.new(restaurant_params)
        restaurant.owner = current_user if current_user.merchant?
        authorize restaurant
        if restaurant.save
          render json: RestaurantSerializer.new(restaurant, viewer: current_user).as_json, status: :created
        else
          render_validation_errors(restaurant)
        end
      end

      def update
        authorize @restaurant
        if @restaurant.update(restaurant_params)
          render json: RestaurantSerializer.new(@restaurant, viewer: current_user).as_json
        else
          render_validation_errors(@restaurant)
        end
      end

      def destroy
        authorize @restaurant
        @restaurant.destroy!
        head :no_content
      end

      private

      def set_restaurant
        @restaurant = Restaurant.includes(:campus, :menu_items).find(params[:id])
      end

      def catalog_filters
        params.permit(*RestaurantsQuery::FILTERS)
      end

      # Solo el administrador puede reasignar el dueño de un local.
      def restaurant_params
        allowed = %i[name category address description campus_id latitude longitude]
        allowed << :owner_id if current_user&.admin?
        params.require(:restaurant).permit(allowed)
      end
    end
  end
end
