# Rol persistido del usuario: 0 = estudiante, 1 = comercio, 2 = administrador.
class AddRoleToUsers < ActiveRecord::Migration[7.1]
  def change
    add_column :users, :role, :integer, null: false, default: 0
    add_index :users, :role
    add_check_constraint :users, "role IN (0, 1, 2)", name: "users_role_valid"
  end
end
