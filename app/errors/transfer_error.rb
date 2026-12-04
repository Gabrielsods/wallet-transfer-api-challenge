class TransferError < StandardError
  def initialize(message = nil)
    super(message)
  end

  class RecordNotFoundError < TransferError
    def initialize(message = "Record not found")
      super(message)
    end
  end
  class WalletNotFoundError < TransferError
    def initialize(message = "Wallet not found")
      super(message)
    end
  end
  class InsufficientFundsError < TransferError
    def initialize(message = "Insufficient funds")
      super(message)
    end
  end
  class InvalidTransferError < TransferError
    def initialize(message = "Invalid transfer")
      super(message)
    end
  end
  class InvalidAmountError < TransferError
    def initialize(message = "Invalid amount")
      super(message)
    end
  end
  class InvalidParamsError < TransferError
    def initialize(message = "Record is invalid")
      super(message)
    end
  end
end
