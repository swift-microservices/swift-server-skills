# Contract

An event's message, topic and what it carries.

`<project>-protos/Sources/LoansProtos/bookshelf/loans/v1/events.proto`:

```proto
syntax = "proto3";

package bookshelf.loans.v1;

import "google/protobuf/timestamp.proto";

// A change to a loan, on bookshelf.loans.v1.loan-events, keyed by loan_id.
message LoanEvent {
  string id = 1;
  string loan_id = 2;
  string book_id = 3;
  LoanEventKind kind = 4;
  google.protobuf.Timestamp occurrence_date = 5;
}

enum LoanEventKind {
  LOAN_EVENT_KIND_UNSPECIFIED = 0;
  LOAN_EVENT_KIND_BORROWED = 1;
  LOAN_EVENT_KIND_RETURNED = 2;
  LOAN_EVENT_KIND_MARKED_OVERDUE = 3;
}
```

- A service's events are messages in its own proto package, in `events.proto`, one `<Resource>Event` per resource, however many services consume them, so each event's one owner decides what it means and when it changes.
- An event's message follows the contract's message and change rules (the **grpc** skill's contracts in the protos package). An incompatible change is a `v2` message on a `v2` topic, published beside `v1` until its last consumer has moved.
- An event's `value` is its message's plain protobuf encoding, and its `key` the resource's id as the message spells it (`loan_id`). A consumer outside the project's Swift packages, such as a warehouse connector, decodes it with the `.proto` files in `<project>-protos`.
- One topic per resource, named as [naming](../SKILL.md#naming) gives it. The plan records each topic's retention, and on Kafka its partitions ([transport](transport.md)).
- An event carries its own `id`, the resource's id and only the fields its consumers need, with no personal data: a topic keeps its events for its retention, out of reach of a person's deletion. A consumer that needs a member's name asks Identity.
