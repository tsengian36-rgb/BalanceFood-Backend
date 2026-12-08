FactoryBot.define do
  factory :campus do
    sequence(:name) { |n| "Campus #{n}" }
    address { "Dirección de prueba" }
    latitude { -33.4665 }
    longitude { -70.5982 }
  end

  factory :restaurant do
    sequence(:name) { |n| "Local #{n}" }
    category { "Casino" }
    address { "Av. Siempre Viva 123" }
    campus
    owner { nil }
  end

  factory :menu_item do
    sequence(:name) { |n| "Plato #{n}" }
    price { 3500 }
    category { "Almuerzo" }
    available { true }
    restaurant
  end

  factory :expense do
    description { "Almuerzo" }
    amount { 3000 }
    spent_on { Date.current }
    user
  end
end
