require "rails_helper"

RSpec.describe User do
  it "normaliza el correo a minúsculas y sin espacios" do
    user = create(:user, email: "  Camila@UTEM.cl ")
    expect(user.email).to eq("camila@utem.cl")
  end

  it "es estudiante por defecto" do
    expect(User.new.role).to eq("student")
  end

  it "rechaza un rol inexistente" do
    user = build(:user, role: "superusuario")
    expect(user).not_to be_valid
    expect(user.errors[:role]).to be_present
  end

  it "exige contraseña de al menos 8 caracteres" do
    user = build(:user, password: "corta")
    expect(user).not_to be_valid
    expect(user.errors[:password]).to include("debe tener al menos 8 caracteres")
  end

  it "calcula el saldo restando solo los gastos del mes" do
    user = create(:user, monthly_allowance: 40_000)
    today = Date.new(2026, 11, 18)
    create(:expense, user: user, amount: 3_500, spent_on: today)
    create(:expense, user: user, amount: 9_999, spent_on: today.prev_month)

    expect(user.spent_in_month(today)).to eq(3_500)
    expect(user.balance_for(today)).to eq(36_500)
  end
end
