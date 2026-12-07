class TransferMoney
  def initialize(sender_id: nil, receiver_id: nil, amount_cents: nil)
    @sender_id = sender_id
    @receiver_id = receiver_id
    @amount_cents = parse_amount_cents(amount_cents)
  end

  def call
    from_wallet = find_wallet!(sender_id)
    to_wallet = find_wallet!(receiver_id)
    raise TransferError::InvalidTransferError if from_wallet == to_wallet

    ActiveRecord::Base.transaction(requires_new: true) do
      [ from_wallet, to_wallet ].sort_by(&:id).each(&:lock!)
      raise TransferError::InsufficientFundsError if from_wallet.balance_cents < amount_cents

      transfer = Transfer.create!(from_wallet: from_wallet, to_wallet: to_wallet, amount_cents: amount_cents)
      from_wallet.update!(balance_cents: from_wallet.balance_cents - amount_cents)
      to_wallet.update!(balance_cents: to_wallet.balance_cents + amount_cents)
      transfer.update!(status: :completed)
      transfer
    end
  rescue TransferError::InsufficientFundsError
    Transfer.create!(from_wallet: from_wallet, to_wallet: to_wallet, amount_cents: amount_cents, status: :failed)
    raise
  end

  private
  attr_reader :sender_id, :receiver_id, :amount_cents

  def parse_amount_cents(value)
    value = Integer(value, 10) if value.is_a?(String) && value.match?(/\A[+-]?[0-9]+\z/)
    unless value.is_a?(Integer)
      raise TransferError::InvalidParamsError, "Amount must be a valid integer"
    end
    raise TransferError::InvalidTransferError unless value.positive?

    value
  end

  def find_wallet!(user_id)
    User.find(user_id).wallet || raise(TransferError::RecordNotFoundError)
  rescue ActiveRecord::RecordNotFound
    raise TransferError::RecordNotFoundError
  end
end
