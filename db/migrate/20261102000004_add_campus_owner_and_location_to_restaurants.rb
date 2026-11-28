# Cada local pertenece a un campus y (opcionalmente) a un usuario comercio que lo administra.
# Los locales existentes quedan asociados a un campus por defecto antes de exigir NOT NULL.
class AddCampusOwnerAndLocationToRestaurants < ActiveRecord::Migration[7.1]
  def up
    add_reference :restaurants, :campus, foreign_key: true
    add_reference :restaurants, :owner, foreign_key: { to_table: :users, on_delete: :nullify }
    add_column :restaurants, :latitude, :decimal, precision: 9, scale: 6
    add_column :restaurants, :longitude, :decimal, precision: 9, scale: 6

    if select_value("SELECT COUNT(*) FROM restaurants").to_i.positive?
      campus_id = select_value(<<~SQL.squish)
        INSERT INTO campuses (name, address, created_at, updated_at)
        VALUES ('Campus por asignar', NULL, NOW(), NOW())
        ON CONFLICT (name) DO UPDATE SET updated_at = NOW()
        RETURNING id
      SQL
      execute "UPDATE restaurants SET campus_id = #{campus_id.to_i} WHERE campus_id IS NULL"
    end

    change_column_null :restaurants, :campus_id, false
    add_index :restaurants, %i[campus_id name], unique: true
    add_check_constraint :restaurants, "latitude IS NULL OR latitude BETWEEN -90 AND 90", name: "restaurants_latitude_range"
    add_check_constraint :restaurants, "longitude IS NULL OR longitude BETWEEN -180 AND 180", name: "restaurants_longitude_range"
  end

  def down
    remove_check_constraint :restaurants, name: "restaurants_longitude_range"
    remove_check_constraint :restaurants, name: "restaurants_latitude_range"
    remove_index :restaurants, %i[campus_id name]
    remove_column :restaurants, :longitude
    remove_column :restaurants, :latitude
    remove_reference :restaurants, :owner, foreign_key: { to_table: :users }
    remove_reference :restaurants, :campus, foreign_key: true
  end
end
