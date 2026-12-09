# Índice parcial para obtener el precio disponible más barato de cada local
# (Restaurant.with_cheapest_price) leyendo solo la primera entrada del índice.
class AddAvailablePriceIndexToMenuItems < ActiveRecord::Migration[7.1]
  def change
    add_index :menu_items, %i[restaurant_id price], where: "available",
                                                     name: "index_menu_items_on_restaurant_id_and_price_available"
  end
end
