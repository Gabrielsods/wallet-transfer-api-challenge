class Transfer < ApplicationRecord
  belongs_to :from_wallet, class_name: 'Wallet'
  belongs_to :to_wallet, class_name: 'Wallet'

  validates :amount_cents, presence: true, numericality: { greater_than: 0 }
  validates :status, presence: true

  enum :status, { pending: 0, completed: 1, failed: 2 }
end
