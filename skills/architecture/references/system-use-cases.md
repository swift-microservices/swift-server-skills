# System use cases

Use cases whose actor is the system rather than a person, and the one effect both a person and the system need.

A use case's actor is a person, through an RPC, or the system: time or a workflow's step, through an activity, or another service's event, through a handler (the **events** skill's consuming events). Use cases never call other use cases synchronously. One run triggering another later through a workflow isn't a use case calling a use case: they are separate runs with separate transactions.

```swift
package protocol MarkLoanOverdueUseCaseProtocol: Sendable {
    /// Marks a loan overdue once its due date has passed, unless it was returned or extended first.
    func callAsFunction(input: MarkLoanOverdueUseCaseInput) async throws(MarkLoanOverdueUseCaseError) -> Loan
}

package struct MarkLoanOverdueUseCaseInput: Sendable {
    package let loanID: UUID

    …
}
```

- A system use case takes no `subject`. Its input names what it acts on. When the step records a user, such as who confirmed, the input names that user, whom the use case that reached the run has already authorized (the **temporal** skill's reaching a run).
- Activities call system use cases only, never user-facing ones. A use case that checks the caller (`ReturnBook`) is never invoked from an activity with an invented identity.
- When a person and the system both need the same effect, each audience has its own use case: `MarkLoanOverdueUseCase` for the worker, and `MarkLoanOverdueByAdministratorUseCase`, which takes `subject` and checks the role. They share the domain rule, on a model or a policy, and the repository's conditional write (`markOverdue(id:)`), and neither calls the other.
- A system use case runs on the worker's database (the **persistence** skill's database roles).

