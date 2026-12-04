class Transfers < ActiveRecord::Migration[8.1]
  def change
    create_table :transfers do |t|
      t.references :from_wallet, null: false, foreign_key: { to_table: :wallets }
      t.references :to_wallet, null: false, foreign_key: { to_table: :wallets }
      t.integer :amount_cents, null: false
      t.integer :status, null: false, default: 0

      t.timestamps
    end
  end
end
