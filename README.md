# Day 3 — Wallet Transfer API

**Level:** Mid-level Ruby on Rails  
**Suggested time:** 90–120 minutes  
**Stack:** Rails API, PostgreSQL, RSpec  
**Focus:** Database transactions, pessimistic locking, race conditions, domain errors, and API error handling

## Scenario

You are building a simple wallet API. Users have wallets containing a balance. They can transfer money to another user's wallet.

The API must guarantee that money is never created or lost, even when requests fail or multiple transfers happen concurrently.

Build the API as if it were part of a real backend service. Keep the implementation understandable; don't build a generic banking framework.

---

## 1. Data model

Create these models:

### User
- `name`
- `email`

### Wallet
- `user_id`
- `balance_cents` — integer, default `0`, not null

Each user has one wallet.

### Transfer
- `from_wallet_id`
- `to_wallet_id`
- `amount_cents` — integer
- `status` — `pending`, `completed`, or `failed`
- `created_at`

A transfer represents an attempt to move money between two wallets.

Add appropriate associations, foreign keys, indexes, and database constraints where useful.

---

## 2. API endpoints

### Create a transfer

`POST /transfers`

Example request:

```json
{
  "transfer": {
    "from_wallet_id": 1,
    "to_wallet_id": 2,
    "amount_cents": 2500
  }
}
```

Expected successful response: `201 Created`, including the transfer and its status.

### List transfers

`GET /transfers`

Support optional filters:
- `from_wallet_id`
- `to_wallet_id`
- `status`

Order results newest first.

### Show a transfer

`GET /transfers/:id`

---

## 3. Business rules

A transfer must satisfy all of the following:

1. Both wallets must exist.
2. The source and destination wallets must be different.
3. `amount_cents` must be a positive integer.
4. The source wallet must have enough funds.
5. A successful transfer subtracts the amount from the source wallet and adds it to the destination wallet.
6. A transfer is marked `completed` only when both balance changes succeed.
7. If any part of the operation fails, neither wallet balance may change.
8. A failed transfer must not leave one wallet debited while the other remains unchanged.
9. The API must not accept a client-provided transfer status.
10. Balances must never become negative.

Use integer cents for all money values. Do not use floating-point values for currency.

---

## 4. Concurrency requirements

This is a central part of the challenge.

### Scenario A — Two withdrawals compete for the same balance

A wallet has `5000` cents. Two concurrent requests each attempt to transfer `4000` cents.

Only one transfer may succeed. The final source balance must never be negative.

### Scenario B — Transfers in opposite directions

Two requests happen concurrently:

- Request A transfers from Wallet 1 to Wallet 2.
- Request B transfers from Wallet 2 to Wallet 1.

Think about how acquiring locks in a consistent order can reduce deadlock risk.

Use PostgreSQL row-level locking through Rails pessimistic locking (`with_lock` or an equivalent approach). Lock the shared wallet records, not the newly created transfer record.

Explain in your README:
- Which records need to be locked, and why?
  - Lock both the sender’s and the receiver’s wallet rows. The transfer reads and updates both balances. Locking both prevents concurrent transfers from using stale balances or overwriting each other’s updates.
- When are the locks released?
  - PostgreSQL releases the locks when the transaction that acquired them commits or rolls back. If the Rails block joins an existing transaction, the locks stay held until that outer transaction ends.
- Why is a database transaction still necessary if you use row locks?
  - The transaction holds the locks through the balance check and updates. It also makes the debit, credit, and transfer status update atomic. If the credit fails after the debit, the debit is rolled back.
- How will you avoid locking wallets in inconsistent orders?
  - Sort the wallets by ascending database ID before locking them. Every code path that locks multiple wallets should follow that same order, regardless of which wallet is the sender.

---

## 5. Error handling

Create a consistent JSON error response.

For example:

```json
{
  "error": {
    "code": "insufficient_funds",
    "message": "The source wallet does not have enough funds."
  }
}
```

At minimum, handle these cases:

| Situation | Suggested HTTP status | Example error code |
|---|---:|---|
| Wallet does not exist | 404 | `wallet_not_found` |
| Same source and destination | 422 | `invalid_transfer` |
| Amount is zero, negative, or not an integer | 422 | `invalid_amount` |
| Insufficient funds | 422 | `insufficient_funds` |

You may implement a small custom error hierarchy and centralize rendering with `rescue_from` in `ApplicationController`.

Important: raise business exceptions inside the transaction when appropriate, and let them propagate outside the transaction so Rails can roll back before the API error handler renders the response. Avoid swallowing an exception inside the transaction.

Do not turn unexpected programming errors or database failures into misleading `422` responses.

---

## 6. Testing requirements

Use request specs for the public API behavior. Add service or model specs where they provide useful isolated coverage.

At minimum, test:

### Successful transfers
- A transfer debits the source wallet.
- A transfer credits the destination wallet.
- The transfer is persisted as completed.
- The response contains the expected transfer data.

### Invalid transfers
- Missing source wallet.
- Missing destination wallet.
- Same wallet used as source and destination.
- Zero amount.
- Negative amount.
- Fractional amount.
- Insufficient funds.
- Client attempts to provide `status`.

### Transaction integrity
- If crediting the destination fails after the debit operation, the source debit is rolled back.
- Neither wallet balance changes when the transfer fails.

### Filtering
- Filter by source wallet.
- Filter by destination wallet.
- Filter by status.
- Combine filters.

### Concurrency
Write a test or a clearly documented test strategy for Scenario A. If reliable concurrency testing is difficult in your local test setup, explain how you would test it against PostgreSQL using separate database connections.

Do not claim a concurrency test passes unless you have actually run it.

---

## 7. Technical expectations

- Use strong parameters.
- Keep business logic out of controller actions.
- Prefer an explicit operation/service object, such as `Transfers::Create`.
- Use a database transaction for the complete money movement.
- Lock the wallet rows that are shared resources.
- Acquire multiple wallet locks in a deterministic order.
- Use database constraints as a final integrity layer where practical.
- Return appropriate HTTP status codes.
- Keep the implementation small and explainable.

You do not need authentication, a payment gateway, background jobs, or a frontend.

---

## 8. What to submit

1. Rails implementation.
2. Migrations and schema changes.
3. Request specs and any useful service/model specs.
4. A short README section explaining:
   - Your transaction boundary.
   - Your locking strategy.
   - How you prevent deadlocks when locking two wallets.
   - How exceptions trigger rollback and become API responses.
   - Any limitations in your concurrency tests.

---

## 9. Interview follow-up questions

Be ready to answer these without looking at your code:

1. Why isn't locking the `Transfer` record sufficient?
2. What does the transaction guarantee that row locking alone does not?
3. What does row locking guarantee that a transaction alone does not?
4. Why should two wallet rows be locked in a consistent order?
5. If an exception is rescued inside the transaction, what can go wrong?
6. Why use integer cents instead of `float` for money?
7. What happens if the process crashes after the source wallet is debited but before the destination wallet is credited?
8. What database constraints would you add as a final safeguard?

---

## Definition of done

- [ ] All endpoints work.
- [ ] Business rules are enforced server-side.
- [ ] Money movement is atomic.
- [ ] Shared wallet rows are locked during the balance check and updates.
- [ ] Multiple wallet locks are acquired consistently.
- [ ] API errors have a consistent shape.
- [ ] Tests cover success, validation failures, rollback, and filtering.
- [ ] Concurrency behavior is tested or clearly explained.
- [ ] README explains the design decisions.

**Suggested timebox:** Spend about 60–75 minutes implementing, 25–35 minutes testing, and 10 minutes writing down your concurrency and transaction reasoning.
