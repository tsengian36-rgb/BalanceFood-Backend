require "swagger_helper"

RSpec.describe "Presupuesto", type: :request do
  let(:student) { create(:student, monthly_allowance: 47_000) }
  let(:Authorization) { "Bearer #{JsonWebToken.encode(student.id)}" }

  path "/api/v1/expenses" do
    get "Lista los gastos del usuario" do
      tags "Gastos"
      security [bearerAuth: []]
      produces "application/json"
      parameter name: :month, in: :query, type: :string, required: false, description: "YYYY-MM"
      response "200", "gastos propios" do
        schema type: :array, items: { "$ref" => "#/components/schemas/expense" }
        before { create(:expense, user: student) }
        run_test!
      end
      response "401", "sin sesión" do
        let(:Authorization) { "" }
        run_test!
      end
    end

    post "Registra un gasto (o el consumo de un plato con menu_item_id)" do
      tags "Gastos"
      security [bearerAuth: []]
      consumes "application/json"
      produces "application/json"
      parameter name: :payload, in: :body, schema: {
        type: :object,
        properties: { expense: { type: :object, properties: { description: { type: :string }, amount: { type: :integer },
                                                               spent_on: { type: :string, format: :date },
                                                               menu_item_id: { type: :integer } } } }
      }

      response "201", "consumo registrado desde la carta" do
        schema "$ref" => "#/components/schemas/expense"
        let(:payload) { { expense: { menu_item_id: create(:menu_item, price: 3200).id, spent_on: Date.current.iso8601 } } }
        run_test! { |response| expect(JSON.parse(response.body)["amount"]).to eq(3200) }
      end

      response "422", "fecha futura" do
        schema "$ref" => "#/components/schemas/error"
        let(:payload) { { expense: { description: "x", amount: 100, spent_on: (Date.current + 3).iso8601 } } }
        run_test!
      end
    end
  end

  path "/api/v1/expenses/{id}" do
    parameter name: :id, in: :path, type: :integer
    let(:id) { create(:expense, user: student).id }

    patch "Edita un gasto propio" do
      tags "Gastos"
      security [bearerAuth: []]
      consumes "application/json"
      parameter name: :payload, in: :body, schema: { type: :object, properties: { expense: { type: :object } } }
      let(:payload) { { expense: { amount: 2500 } } }

      response "200", "editado" do
        run_test!
      end
      response "403", "gasto de otro usuario" do
        let(:id) { create(:expense).id }
        run_test!
      end
    end

    delete "Elimina un gasto propio" do
      tags "Gastos"
      security [bearerAuth: []]
      response "204", "eliminado" do
        run_test!
      end
      response "404", "no existe" do
        let(:id) { 0 }
        run_test!
      end
    end
  end

  path "/api/v1/summary" do
    get "Resumen del mes: saldo, presupuesto diario, proyección y alertas" do
      tags "Presupuesto"
      security [bearerAuth: []]
      produces "application/json"
      response "200", "resumen" do
        schema type: :object,
               properties: {
                 monthly_allowance: { type: :integer }, spent: { type: :integer }, balance: { type: :integer },
                 remaining_business_days: { type: :integer }, daily_budget: { type: :integer },
                 status: { type: :string, enum: %w[critico medio holgado] },
                 projected_end_balance: { type: :integer }, runs_out_on: { type: :string, nullable: true },
                 alert: { type: :object, properties: { level: { type: :string }, message: { type: :string } } },
                 by_category: { type: :array }, last_days: { type: :array }
               },
               required: %w[balance daily_budget status alert]
        run_test!
      end
    end
  end

  path "/api/v1/recommendations" do
    get "Platos que alcanzan con el presupuesto diario" do
      tags "Presupuesto"
      security [bearerAuth: []]
      produces "application/json"
      parameter name: :budget, in: :query, type: :integer, required: false, description: "Por defecto, el saldo del mes"
      parameter name: :campus_id, in: :query, type: :integer, required: false

      response "200", "recomendaciones" do
        let(:budget) { 40_000 }
        run_test!
      end
      response "422", "saldo inválido" do
        let(:budget) { -5 }
        run_test!
      end
    end
  end
end
