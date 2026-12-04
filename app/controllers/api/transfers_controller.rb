class Api::TransfersController < ApplicationController
  rescue_from TransferError, with: :handle_transfer_error

  before_action :check_valid_amount_cents, only: [ :create ]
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

  def parse_amount_cents
    params[:transfer][:amount_cents] = parse_integer!(params[:transfer][:amount_cents]) if params[:transfer][:amount_cents].present?
  end


  def set_transfer
    @transfer = Transfer.find(params[:id])
  end

  def handle_transfer_error(e)
    render json: { error: { code: e.class.name, message: e.message } }, status: :unprocessable_content
  end

  def transfer_params
    params.require(:transfer)
          .permit(:sender_id, :receiver_id, :amount_cents)
          .compact_blank
          .to_h
          .symbolize_keys
  end

  def transfer_filter_params
    params.permit(:sender_id, :receiver_id, :status)
          .compact_blank
          .to_h
          .symbolize_keys
  end

  def check_valid_amount_cents
    Integer(transfer_params[:amount_cents])
  rescue ArgumentError, TypeError
    record = Transfer.new
    record.errors.add(:amount, "must be a valid integer")
    raise TransferError::InvalidParamsError, record.errors.full_messages.join(", ")
  end
end
