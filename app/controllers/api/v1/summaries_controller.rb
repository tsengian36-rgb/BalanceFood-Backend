module Api
  module V1
    # GET /api/v1/summary — panel financiero del mes del usuario autenticado.
    class SummariesController < ApplicationController
      def show
        render json: MonthlySummaryService.new(current_user).call
      end
    end
  end
end
