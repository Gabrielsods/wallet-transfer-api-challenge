class Transfer < ApplicationRecord
  belongs_to :from_wallet, class_name: "Wallet"
  belongs_to :to_wallet, class_name: "Wallet"

  validates :from_wallet, presence: true
  validates :to_wallet, presence: true
  validates :amount_cents, presence: true, numericality: { only_integer: true, greater_than: 0 }
  validates :status, presence: true

  validate :from_wallet_and_to_wallet_are_different

  enum :status, { pending: 0, completed: 1, failed: 2 }, default: :pending

  scope :by_sender, ->(from_wallet_id) { where(from_wallet_id: from_wallet_id) }
  scope :by_receiver, ->(to_wallet_id) { where(to_wallet_id: to_wallet_id) }
  scope :by_status, ->(status) { where(status: status) }

  def self.filtered(from_wallet_id: nil, to_wallet_id: nil, status: nil)
    transfers = all
    transfers = transfers.by_sender(from_wallet_id) if from_wallet_id.present?
    transfers = transfers.by_receiver(to_wallet_id) if to_wallet_id.present?
    transfers = transfers.by_status(status) if status.present?
    transfers
  end

  private

  def from_wallet_and_to_wallet_are_different
    errors.add(:to_wallet, "must be different from the source wallet") if from_wallet && from_wallet == to_wallet
  end
end
