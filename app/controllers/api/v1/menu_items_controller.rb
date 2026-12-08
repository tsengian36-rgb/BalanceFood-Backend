module Api
  module V1
    class MenuItemsController < ApplicationController
      skip_before_action :authenticate_request!, only: %i[index show]
      before_action :authenticate_if_token_present, only: %i[index show]
      before_action :set_menu_item, only: %i[show update destroy]

      # GET /api/v1/menu_items?restaurant_id=&campus_id=&category=&min_price=&max_price=&q=&available=
      def index
        authorize MenuItem
        scope = MenuItem.includes(restaurant: :campus).joins(:restaurant)
        scope = scope.where(restaurant_id: params[:restaurant_id]) if params[:restaurant_id].present?
        scope = scope.where(restaurants: { campus_id: params[:campus_id] }) if params[:campus_id].present?
        scope = scope.where(category: params[:category]) if params[:category].present?
        scope = scope.where("menu_items.price >= ?", params[:min_price].to_i) if params[:min_price].present?
        scope = scope.where("menu_items.price <= ?", params[:max_price].to_i) if params[:max_price].present?
        scope = scope.where("menu_items.name ILIKE ?", "%#{MenuItem.sanitize_sql_like(params[:q])}%") if params[:q].present?
        scope = scope.available if params[:available] == "true"
        render json: MenuItemSerializer.collection(scope.order(:price, :name), viewer: current_user)
      end

      def show
        authorize @menu_item
        render json: MenuItemSerializer.new(@menu_item, viewer: current_user).as_json
      end

      # El local se toma del cuerpo; la política verifica que el usuario pueda administrarlo.
      def create
        menu_item = MenuItem.new(menu_item_params)
        menu_item.restaurant = Restaurant.find_by(id: menu_item_params[:restaurant_id])
        return render_validation_errors(menu_item.tap(&:validate)) if menu_item.restaurant.nil?

        authorize menu_item
        if menu_item.save
          render json: MenuItemSerializer.new(menu_item, viewer: current_user).as_json, status: :created
        else
          render_validation_errors(menu_item)
        end
      end

      # No se permite mover un plato a un local ajeno: restaurant_id no es editable.
      def update
        authorize @menu_item
        if @menu_item.update(menu_item_params.except(:restaurant_id))
          render json: MenuItemSerializer.new(@menu_item, viewer: current_user).as_json
        else
          render_validation_errors(@menu_item)
        end
      end

      def destroy
        authorize @menu_item
        @menu_item.destroy!
        head :no_content
      end

      private

      def set_menu_item
        @menu_item = MenuItem.includes(restaurant: :campus).find(params[:id])
      end

      def menu_item_params
        params.require(:menu_item).permit(:restaurant_id, :name, :description, :price, :category, :available)
      end
    end
  end
end
