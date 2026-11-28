# El saldo ya no se edita a mano: el usuario registra el monto mensual de su beca
# y el saldo disponible se calcula restando los gastos del mes.
class RenameCurrentBalanceToMonthlyAllowance < ActiveRecord::Migration[7.1]
  def change
    remove_check_constraint :users, "current_balance >= 0", name: "users_balance_non_negative"
    rename_column :users, :current_balance, :monthly_allowance
    add_check_constraint :users, "monthly_allowance >= 0", name: "users_monthly_allowance_non_negative"
  end
end
