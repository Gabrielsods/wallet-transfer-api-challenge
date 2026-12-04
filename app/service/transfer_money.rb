class TransferMoney
  def initialize(sender_id:, receiver_id:, amount_cents:)
    @sender_id = sender_id
    @receiver_id = receiver_id
    @amount_cents = amount_cents.to_i
  end

  def call
    ActiveRecord::Base.transaction do
      [ from_wallet, to_wallet ].sort_by(&:id).each(&:lock!)

      validate_transfer!

      from_wallet.update!(balance_cents: from_wallet.balance_cents - amount_cents)
      to_wallet.update!(balance_cents: to_wallet.balance_cents + amount_cents)
      transfer.update!(status: :completed)
      transfer
    end
  rescue TransferError => e
    transfer.update!(status: :failed) if transfer.persisted? && transfer.status == "pending"
    raise e
  end

  private
  attr_reader :transfer, :sender_id, :receiver_id, :amount_cents

  def transfer
    @transfer ||= create_transfer_record(sender_id, receiver_id, amount_cents)
  end


  def from_wallet
    @from_wallet ||= User.find(sender_id).wallet
  end

  def to_wallet
    @to_wallet ||= User.find(receiver_id).wallet
  end

  def validate_transfer!
    raise TransferError::InvalidTransferError if transfer.nil? || amount_cents <= 0
    raise TransferError::InsufficientFundsError if from_wallet.balance_cents < amount_cents
    raise TransferError::InvalidTransferError if from_wallet == to_wallet
  end

  def create_transfer_record(sender_id, receiver_id, amount_cents)
    transfer = Transfer.create!(
      from_wallet: from_wallet,
      to_wallet: to_wallet,
      amount_cents: amount_cents,
      status: :pending
    )
    transfer
  rescue ActiveRecord::RecordNotFound
    raise TransferError::RecordNotFoundError
  end
end
