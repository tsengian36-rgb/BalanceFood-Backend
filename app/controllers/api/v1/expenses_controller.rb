module Api
  module V1
    class ExpensesController < ApplicationController
      before_action :set_expense, only: %i[show update destroy]

      # GET /api/v1/expenses?month=YYYY-MM — por defecto, todos los gastos del usuario.
      def index
        authorize Expense
        scope = policy_scope(Expense).includes(menu_item: :restaurant).order(spent_on: :desc, id: :desc)
        scope = scope.in_month(month) if month
        render json: ExpenseSerializer.collection(scope)
      end

      def show
        authorize @expense
        render json: ExpenseSerializer.new(@expense).as_json
      end

      def create
        expense = current_user.expenses.new(expense_params)
        authorize expense
        if expense.save
          render json: ExpenseSerializer.new(expense).as_json, status: :created
        else
          render_validation_errors(expense)
        end
      end

      def update
        authorize @expense
        if @expense.update(expense_params)
          render json: ExpenseSerializer.new(@expense).as_json
        else
          render_validation_errors(@expense)
        end
      end

      def destroy
        authorize @expense
        @expense.destroy!
        head :no_content
      end

      private

      # Se busca entre todos los gastos para que la política responda 403 si el gasto es ajeno.
      def set_expense
        @expense = Expense.includes(menu_item: :restaurant).find(params[:id])
      end

      def month
        return nil if params[:month].blank?

        Date.strptime(params[:month], "%Y-%m")
      rescue Date::Error
        nil
      end

      def expense_params
        params.require(:expense).permit(:description, :amount, :spent_on, :menu_item_id)
      end
    end
  end
end
