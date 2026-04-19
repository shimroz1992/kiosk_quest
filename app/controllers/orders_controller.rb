# frozen_string_literal: true

class OrdersController < ApplicationController
  def create
    result = OrderCalculator.call(params[:items])
    render json: result, status: :created
  rescue OrderCalculator::ValidationError => e
    render json: { error: e.message }, status: :bad_request
  end
end