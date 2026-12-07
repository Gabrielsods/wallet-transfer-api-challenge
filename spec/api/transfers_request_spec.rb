require 'rails_helper'

RSpec.describe "Transfers API", type: :request do
  let(:headers) { { "ACCEPT" => "application/json" } }

  describe "GET /transfers" do
    let(:sender) { User.create!(name: "Sender", email: "sender@example.com") }
    let(:receiver) { User.create!(name: "Receiver", email: "receiver@example.com") }
    let(:sender_wallet) { Wallet.create!(user: sender, balance_cents: 100) }
    let(:receiver_wallet) { Wallet.create!(user: receiver, balance_cents: 100) }
    let!(:completed_transfer) { Transfer.create!(from_wallet: sender_wallet, to_wallet: receiver_wallet, amount_cents: 50, status: :completed) }
    let!(:pending_transfer) { Transfer.create!(from_wallet: sender_wallet, to_wallet: receiver_wallet, amount_cents: 30, status: :pending) }

    it "lists all transfers" do
      get "/transfers", headers: headers
      expect(response).to have_http_status(:success)
      expect(response_json).to include(JSON.parse(completed_transfer.to_json))
      expect(response_json).to include(JSON.parse(pending_transfer.to_json))
    end

    describe "filtered by from_wallet_id" do
      it "returns transfers filtered by from_wallet_id" do
        get "/transfers", params: { from_wallet_id: sender_wallet.id }, headers: headers
        expect(response).to have_http_status(:success)
        expect(response_json).to include(JSON.parse(completed_transfer.to_json))
        expect(response_json).to include(JSON.parse(pending_transfer.to_json))
      end
    end

    describe "filtered by receiver_id" do
      it "returns transfers filtered by to_wallet_id" do
        get "/transfers", params: { to_wallet_id: receiver_wallet.id }, headers: headers
        expect(response).to have_http_status(:success)
        expect(response_json).to include(JSON.parse(completed_transfer.to_json))
        expect(response_json).to include(JSON.parse(pending_transfer.to_json))
      end
    end

    describe "filtered by status" do
      it "returns transfers filtered by status" do
        get "/transfers", params: { status: "pending" }, headers: headers
        expect(response).to have_http_status(:success)
        expect(response_json).to include(JSON.parse(pending_transfer.to_json))
      end
    end
    describe "filtered by from_wallet_id and to_wallet_id" do
      it "returns transfers filtered by from_wallet_id and to_wallet_id" do
        get "/transfers", params: { from_wallet_id: sender_wallet.id, to_wallet_id: receiver_wallet.id }, headers: headers
        expect(response).to have_http_status(:success)
        expect(response_json).to include(JSON.parse(completed_transfer.to_json))
        expect(response_json).to include(JSON.parse(pending_transfer.to_json))
      end
    end

    describe "filtered by from_wallet_id and status" do
      it "returns transfers filtered by from_wallet_id and status" do
        get "/transfers", params: { from_wallet_id: sender_wallet.id, status: "pending" }, headers: headers
        expect(response).to have_http_status(:success)
        expect(response_json).to include(JSON.parse(pending_transfer.to_json))
      end
    end

    describe "when no transfer exists" do
      it "returns an empty array" do
        get "/transfers", params: { from_wallet_id: 999, to_wallet_id: 999 }, headers: headers
        expect(response).to have_http_status(:success)
        expect(response_json).to eq([])
      end
    end
  end

  describe "POST /transfers" do
    let(:sender) { User.create!(name: "Sender", email: "sender@example.com") }
    let(:receiver) { User.create!(name: "Receiver", email: "receiver@example.com") }
    let!(:sender_wallet) { Wallet.create!(user: sender, balance_cents: 100) }
    let!(:receiver_wallet) { Wallet.create!(user: receiver, balance_cents: 100) }

    let(:params) { { transfer: { sender_id: sender.id, receiver_id: receiver.id, amount_cents: 50 } } }
    it "creates a new transfer" do
      post "/transfers", params: params, headers: headers
      expect(response).to have_http_status(:success)
      expect(response_json["transfer"]["from_wallet_id"]).to eq(sender_wallet.id)
      expect(response_json["transfer"]["to_wallet_id"]).to eq(receiver_wallet.id)
      expect(response_json["transfer"]["amount_cents"]).to eq(50)
      expect(response_json["transfer"]["status"]).to eq("completed")
      expect(sender_wallet.reload.balance_cents).to eq(50)
      expect(receiver_wallet.reload.balance_cents).to eq(150)
    end

    describe "when one of the wallets not exists" do
      describe "when sender wallet does not exist" do
        let(:params) { { transfer: { sender_id: 999, receiver_id: receiver.id, amount_cents: 50 } } }
        it "returns an error" do
          post "/transfers", params: params, headers: headers
          expect(response).to have_http_status(:unprocessable_content)
          expect(response_json["error"]["code"]).to eq("TransferError::RecordNotFoundError")
          expect(response_json["error"]["message"]).to eq("Record not found")
        end
      end

      describe "when receiver wallet does not exist" do
        let(:params) { { transfer: { sender_id: sender.id, receiver_id: 999, amount_cents: 50 } } }
        it "returns an error" do
          post "/transfers", params: params, headers: headers
          expect(response).to have_http_status(:unprocessable_content)
          expect(response_json["error"]["code"]).to eq("TransferError::RecordNotFoundError")
          expect(response_json["error"]["message"]).to eq("Record not found")
        end
      end
    end

    describe "source wallet and destination wallet must be different" do
      let(:params) { { transfer: { sender_id: sender.id, receiver_id: sender.id, amount_cents: 50 } } }
      it "returns an error" do
        post "/transfers", params: params, headers: headers
        expect(response).to have_http_status(:unprocessable_content)
        expect(response_json["error"]["code"]).to eq("TransferError::InvalidTransferError")
        expect(response_json["error"]["message"]).to eq("Invalid transfer")
      end
    end

    describe "when amount_cents is not positive" do
      let(:params) { { transfer: { sender_id: sender.id, receiver_id: receiver.id, amount_cents: -10 } } }
      it "returns an error" do
        post "/transfers", params: params, headers: headers
        expect(response).to have_http_status(:unprocessable_content)
        expect(response_json["error"]["code"]).to eq("TransferError::InvalidTransferError")
        expect(response_json["error"]["message"]).to eq("Invalid transfer")
      end
    end

    describe "source wallet must have sufficient balance" do
      let(:params) { { transfer: { sender_id: sender.id, receiver_id: receiver.id, amount_cents: 200 } } }
      it "returns an error" do
        post "/transfers", params: params, headers: headers
        expect(response).to have_http_status(:unprocessable_content)
        expect(response_json["error"]["code"]).to eq("TransferError::InsufficientFundsError")
        expect(response_json["error"]["message"]).to eq("Insufficient funds")
        expect(sender_wallet.reload.balance_cents).to eq(100)
        expect(receiver_wallet.reload.balance_cents).to eq(100)
        expect(Transfer.last.status).to eq("failed")
      end
    end

    describe "ensure balance never be negative" do
      let(:params) { { transfer: { sender_id: sender.id, receiver_id: receiver.id, amount_cents: 200 } } }
      it "returns an error and does not change balances" do
        post "/transfers", params: params, headers: headers
        expect(response).to have_http_status(:unprocessable_content)
        expect(response_json["error"]["code"]).to eq("TransferError::InsufficientFundsError")
        expect(response_json["error"]["message"]).to eq("Insufficient funds")
        expect(sender_wallet.reload.balance_cents).to eq(100)
        expect(receiver_wallet.reload.balance_cents).to eq(100)
        expect(Transfer.last.status).to eq("failed")
      end
    end

    describe "concurrent transfers" do
      let(:params) { { transfer: { sender_id: sender.id, receiver_id: receiver.id, amount_cents: 50 } } }
      it "handles concurrent transfers correctly", concurrency: true do
        threads = []
        5.times do
          threads << Thread.new do
            post "/transfers", params: params, headers: headers
          end
        end
        threads.each(&:join)
        expect(sender_wallet.reload.balance_cents).to be >= 0
        expect(receiver_wallet.reload.balance_cents).to be >= 0
      end
    end

    describe "when amount is a float" do
      let(:params) { { transfer: { from_wallet_id: sender_wallet.id, to_wallet_id: receiver_wallet.id, amount_cents: 50.5 } } }
      it "returns an error" do
        post "/transfers", params: params, headers: headers, as: :json
        expect(response).to have_http_status(:unprocessable_content)
        expect(response_json["error"]["code"]).to eq("TransferError::InvalidParamsError")
        expect(response_json["error"]["message"]).to eq("Amount must be a valid integer")
        expect(sender_wallet.reload.balance_cents).to eq(100)
        expect(receiver_wallet.reload.balance_cents).to eq(100)
      end
    end

    describe "when the amount is 0" do
      let(:params) { { transfer: { from_wallet_id: sender_wallet.id, to_wallet_id: receiver_wallet.id, amount_cents: 0 } } }
      it "returns an error" do
        post "/transfers", params: params, headers: headers, as: :json
        expect(response).to have_http_status(:unprocessable_content)
        expect(response_json["error"]["code"]).to eq("TransferError::InvalidTransferError")
        expect(response_json["error"]["message"]).to eq("Invalid transfer")
        expect(sender_wallet.reload.balance_cents).to eq(100)
        expect(receiver_wallet.reload.balance_cents).to eq(100)
      end
    end

    describe "rollback if the transfer fails" do
      let(:params) { { transfer: { from_wallet_id: sender_wallet.id, to_wallet_id: receiver_wallet.id, amount_cents: 150 } } }
      before do
        allow_any_instance_of(Transfer).to receive(:save!).and_raise(TransferError::InsufficientFundsError)
      end

      it "does not change the sender or receiver wallet balances" do
        post "/transfers", params: params, headers: headers, as: :json
        expect(response).to have_http_status(:unprocessable_content)
        expect(sender_wallet.reload.balance_cents).to eq(100)
        expect(receiver_wallet.reload.balance_cents).to eq(100)
      end
    end
  end

  describe "GET /transfers/:id" do
    let(:sender) { User.create!(name: "Sender", email: "sender@example.com") }
    let(:receiver) { User.create!(name: "Receiver", email: "receiver@example.com") }
    let(:sender_wallet) { Wallet.create!(user: sender, balance_cents: 100) }
    let(:receiver_wallet) { Wallet.create!(user: receiver, balance_cents: 100) }
    let!(:transfer) { Transfer.create!(from_wallet: sender_wallet, to_wallet: receiver_wallet, amount_cents: 50, status: :completed) }

    it "returns the transfer details" do
      get "/transfers/#{transfer.id}", headers: headers
      expect(response).to have_http_status(:ok)
      expect(response_json["id"]).to eq(transfer.id)
      expect(response_json["status"]).to eq("completed")
    end

    describe "when the transfer does not exist" do
      it "returns a not found error" do
        get "/transfers/0", headers: headers
        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
