# Un local no puede publicar dos platos con el mismo nombre; índices para los filtros del catálogo.
class AddSearchIndexesToMenuItems < ActiveRecord::Migration[7.1]
  def change
    add_index :menu_items, %i[restaurant_id name], unique: true
    add_index :menu_items, :category
    add_index :menu_items, :available
  end
end
