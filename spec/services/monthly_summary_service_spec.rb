require "rails_helper"

RSpec.describe MonthlySummaryService do
  let(:user) { create(:student, monthly_allowance: 44_000) }
  # Lunes 16 de noviembre de 2026: van 11 días hábiles (con hoy) y quedan 11.
  let(:today) { Date.new(2026, 11, 16) }

  def summary
    described_class.new(user, today: today).call
  end

  it "calcula saldo, presupuesto diario y estado" do
    create(:expense, user: user, amount: 11_000, spent_on: today)
    result = summary
    expect(result[:spent]).to eq(11_000)
    expect(result[:balance]).to eq(33_000)
    expect(result[:remaining_business_days]).to eq(11)
    expect(result[:daily_budget]).to eq(3_000)
    expect(result[:status]).to eq("medio")
  end

  it "avisa cuando al ritmo actual el saldo no alcanza a fin de mes" do
    create(:expense, user: user, amount: 33_000, spent_on: today) # 3.000 por día hábil transcurrido
    result = summary
    expect(result[:projected_end_balance]).to be < 0
    expect(result[:runs_out_on]).to eq("2026-11-20")
    expect(result[:alert][:level]).to eq("warning")
  end

  it "marca peligro si se gastó más que la beca" do
    create(:expense, user: user, amount: 50_000, spent_on: today)
    expect(summary[:alert][:level]).to eq("danger")
    expect(summary[:daily_budget]).to eq(0)
  end

  it "agrupa por categoría y entrega los últimos 7 días" do
    item = create(:menu_item, category: "Almuerzo", price: 3_000)
    create(:expense, user: user, menu_item: item, amount: 3_000, spent_on: today)
    create(:expense, user: user, amount: 1_000, spent_on: today - 1)

    result = summary
    expect(result[:by_category]).to eq([{ category: "Almuerzo", total: 3_000 }, { category: "Otros", total: 1_000 }])
    expect(result[:last_days].size).to eq(7)
    expect(result[:last_days].last).to eq(date: "2026-11-16", total: 3_000)
  end
end
