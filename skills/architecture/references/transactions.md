# Transactions

What a use case's transaction holds, how it decides atomically with its writes, and how an effect it makes stays idempotent. The transaction is swift-persistence's `withTransaction(_:)`; its statements are the **persistence** skill's.

- A transaction holds what must all succeed or all fail: its writes, its decisions and, last in its closure, any durable effect outside the database that must exist only with them. An effect that fails throws, so every write rolls back with it: all or none.
- Every other call goes before the transaction.
- A decision that must be atomic with its write happens inside the closure (the loan limit) and throws the use case's case, which the transaction rethrows after rolling back.
- A rule over a count, such as the loan limit, first locks what it counts (`lockLoans(userID:)`); the lock ends with the transaction. A rule a constraint can state, such as a unique index, is that constraint, mapped to a case.
- A state change is the repository's conditional write (the **persistence** skill's repositories and statements). A use case for a person maps its `nil` to its case (`alreadyReturned`), reading the row in the same transaction first when a missing row answers differently (`loanNotFound`). A system use case, which an activity may run twice, maps it to the row as it stands, read in the same transaction, so a repeat reports the state the first run reached: `MarkLoanOverdue` returns the loan, overdue, returned or not yet due, and throws `loanNotFound` only when there's no loan.
- An edit a person makes to what they read, such as an administrator's change to a book in Catalog's `UpdateBook`, is checked against the version they read, so a stale edit fails as a conflict. The row carries `version`, the read returns it as the resource's `etag`, the update's input carries it, and the repository's conditional write names it: `UPDATE books SET …, version = version + 1 WHERE id = $1 AND version = $2`. No row back is `bookNotFound` when a read in the same transaction finds none, and `versionConflict` otherwise.
- An idempotent create is the repository's one statement, which inserts the row or returns the one its key's first request made (the **persistence** skill's repositories and statements). A rule over a count checks after the create, counting the row it returned.
- An effect made inside the transaction is idempotent end to end. The row is keyed by the request's idempotency key and the effect by the row: a retried request gets back its row and repeats the effect under the same key, and the effect happens once (the **temporal** skill's starting a run).
- The effect is last because the database can't take it back. It outlives a commit that fails, so it reads the rows before it acts and acts only on committed ones.
- While the effect waits it holds the transaction's connection, so an outage of the effect's system stalls its role's pool: the cost of all or none.
- The scope, its repositories and every task the closure starts end with the closure.

