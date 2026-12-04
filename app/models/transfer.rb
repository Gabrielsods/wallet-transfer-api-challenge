class Transfer < ApplicationRecord
  belongs_to :from_wallet, class_name: "Wallet"
  belongs_to :to_wallet, class_name: "Wallet"

  validates :from_wallet, presence: true
  validates :to_wallet, presence: true
  validates :amount_cents, presence: true, numericality: { only_integer: true, greater_than: 0 }
  validates :status, presence: true

  validate :from_wallet_and_to_wallet_are_different
  validate :amount_cents_is_positive

  enum :status, { pending: 0, completed: 1, failed: 2 }, default: :pending

  scope :by_sender, ->(sender_id) { where(from_wallet_id: sender_id) }
  scope :by_receiver, ->(receiver_id) { where(to_wallet_id: receiver_id) }
  scope :by_status, ->(status) { where(status: status) }

  def self.filtered(sender_id: nil, receiver_id: nil, status: nil)
    transfers = all
    transfers = transfers.by_sender(sender_id) if sender_id.present?
    transfers = transfers.by_receiver(receiver_id) if receiver_id.present?
    transfers = transfers.by_status(status) if status.present?
    transfers
  end

  private

  def from_wallet_and_to_wallet_are_different
    if from_wallet == to_wallet
      raise TransferError::InvalidTransferError
    end
  end

  def amount_cents_is_positive
    if amount_cents.present? && amount_cents <= 0
      raise TransferError::InvalidTransferError
    end
  end
end
