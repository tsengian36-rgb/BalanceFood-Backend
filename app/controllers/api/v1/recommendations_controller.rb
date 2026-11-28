module Api
  module V1
    # GET /api/v1/recommendations?budget=&campus_id=
    # Si no se envía budget se usa el saldo disponible del usuario en el mes.
    class RecommendationsController < ApplicationController
      def index
        budget = params[:budget].present? ? Integer(params[:budget], exception: false) : current_user.balance_for
        if budget.nil? || (params[:budget].present? && budget.negative?)
          return render json: { error: "El saldo debe ser un número entero mayor o igual a 0", code: "invalid",
                                details: { budget: ["debe ser un entero mayor o igual a 0"] } },
                        status: 422
        end

        render json: BudgetRecommendationService.new(balance: budget, campus_id: params[:campus_id].presence).call
      end
    end
  end
end
