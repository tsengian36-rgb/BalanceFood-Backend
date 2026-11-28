class CreateCampuses < ActiveRecord::Migration[7.1]
  def change
    create_table :campuses do |t|
      t.string :name, null: false
      t.string :address
      t.decimal :latitude, precision: 9, scale: 6
      t.decimal :longitude, precision: 9, scale: 6
      t.timestamps
    end
    add_index :campuses, :name, unique: true
    add_check_constraint :campuses, "latitude IS NULL OR latitude BETWEEN -90 AND 90", name: "campuses_latitude_range"
    add_check_constraint :campuses, "longitude IS NULL OR longitude BETWEEN -180 AND 180", name: "campuses_longitude_range"
  end
end
