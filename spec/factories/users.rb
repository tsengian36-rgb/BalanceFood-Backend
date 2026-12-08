FactoryBot.define do
  factory :user do
    sequence(:name) { |n| "Usuario #{n}" }
    sequence(:email) { |n| "usuario#{n}@balancefood.cl" }
    password { "Password123" }
    monthly_allowance { 47_000 }
    role { :student }

    factory :student
    factory :merchant do
      role { :merchant }
      monthly_allowance { 0 }
    end
    factory :admin do
      role { :admin }
      monthly_allowance { 0 }
    end
  end
end
