require "rails_helper"

RSpec.describe Expense do
  it "no acepta montos cero o negativos" do
    expect(build(:expense, amount: 0)).not_to be_valid
    expect(build(:expense, amount: -100)).not_to be_valid
  end

  it "no acepta fechas futuras" do
    expense = build(:expense, spent_on: Date.current + 1)
    expect(expense).not_to be_valid
    expect(expense.errors[:spent_on]).to include("no puede ser una fecha futura")
  end

  it "completa monto y descripción desde el plato consumido" do
    item = create(:menu_item, name: "Cazuela", price: 3600)
    expense = create(:expense, menu_item: item, amount: nil, description: nil)
    expect(expense.amount).to eq(3600)
    expect(expense.description).to eq("Cazuela — #{item.restaurant.name}")
  end
end
