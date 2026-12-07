class Api::TransfersController < ApplicationController
  rescue_from TransferError, with: :handle_transfer_error

  before_action :set_transfer, only: [ :show ]

  def index
    @transfers = Transfer.filtered(**transfer_filter_params)
    render json: @transfers
  end

  def create
    @transfer = TransferMoney.new(**transfer_params).call
    render json: { transfer: @transfer, status: "success" }
  end

  def show
    render json: @transfer
  end

  private

  def set_transfer
    @transfer = Transfer.find(params[:id])
  end

  def handle_transfer_error(e)
    render json: { error: { code: e.class.name, message: e.message } }, status: :unprocessable_content
  end

  def transfer_params
    params.expect(transfer: %i[sender_id receiver_id amount_cents])
          .to_h
          .symbolize_keys
  end

  def transfer_filter_params
    params.permit(:from_wallet_id, :to_wallet_id, :status)
          .compact_blank
          .to_h
          .symbolize_keys
  end
end
