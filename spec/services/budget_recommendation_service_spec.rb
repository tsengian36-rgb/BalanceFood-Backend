require "rails_helper"

RSpec.describe BudgetRecommendationService do
  # Miércoles 14 de octubre de 2026: quedan 13 días hábiles (14 al 30 de octubre).
  let(:today) { Date.new(2026, 10, 14) }

  it "cuenta solo días hábiles restantes del mes" do
    expect(described_class.new(balance: 0, today: today).remaining_days).to eq(13)
  end

  it "clasifica el saldo crítico, medio y holgado" do
    expect(described_class.new(balance: 20_000, today: today).status).to eq("critico")   # 1.538/día
    expect(described_class.new(balance: 56_000, today: today).status).to eq("medio")     # 4.307/día
    expect(described_class.new(balance: 140_000, today: today).status).to eq("holgado")  # 10.769/día
  end

  it "en el último día hábil el presupuesto diario es todo el saldo" do
    service = described_class.new(balance: 9_000, today: Date.new(2026, 10, 30))
    expect(service.remaining_days).to eq(1)
    expect(service.daily_budget).to eq(9_000)
  end

  it "trata un saldo negativo como cero" do
    expect(described_class.new(balance: -5_000, today: today).daily_budget).to eq(0)
  end

  it "recomienda solo platos disponibles dentro del presupuesto, del más caro al más barato" do
    barato = create(:menu_item, name: "Completo", price: 2_200)
    justo = create(:menu_item, name: "Menú del día", price: 4_300)
    caro = create(:menu_item, name: "Lomo a lo pobre", price: 6_500)
    agotado = create(:menu_item, name: "Sopa", price: 1_500, available: false)

    result = described_class.new(balance: 56_000, today: today).call # 4.307 por día
    ids = result[:recommendations].map { |r| r[:id] }

    expect(ids).to eq([justo.id, barato.id])
    expect(ids).not_to include(caro.id, agotado.id)
  end

  it "filtra por campus" do
    macul = create(:campus, name: "Macul")
    central = create(:campus, name: "Central")
    en_macul = create(:menu_item, price: 2_000, restaurant: create(:restaurant, campus: macul))
    create(:menu_item, price: 2_000, restaurant: create(:restaurant, campus: central))

    result = described_class.new(balance: 56_000, today: today, campus_id: macul.id).call
    expect(result[:recommendations].map { |r| r[:id] }).to eq([en_macul.id])
  end
end
