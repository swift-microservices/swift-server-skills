# Contracts

What a service promises its callers over gRPC, and how a change keeps that promise for the callers already deployed.

## Contents
- Contracts in the protos package
- A service's gRPC services
- An internal service
- Lists and pages
- Status codes

## Contracts in the protos package

`<project>-protos/Sources/LoansProtos/bookshelf/loans/v1/loans.proto`:

```proto
syntax = "proto3";

package bookshelf.loans.v1;

import "google/protobuf/empty.proto";
import "google/protobuf/timestamp.proto";

message Loan {
  string id = 1;
  string user_id = 2;
  string book_id = 3;
  LoanStatus status = 4;
  google.protobuf.Timestamp due_date = 5;
  google.protobuf.Timestamp creation_date = 6;
}

enum LoanStatus {
  LOAN_STATUS_UNSPECIFIED = 0;
  LOAN_STATUS_ACTIVE = 1;
  LOAN_STATUS_OVERDUE = 2;
  LOAN_STATUS_RETURNED = 3;
}

message BorrowBookRequest {
  string book_id = 1;
  string idempotency_key = 2;
}

message ReturnBookRequest {
  string loan_id = 1;
}

message ListLoansRequest {
  int32 page_size = 1;
  int32 page = 2;
}

message ListLoansResponse {
  repeated Loan loans = 1;
  PageInfo page_info = 2;
}

message PageInfo {
  int32 page = 1;
  int32 page_size = 2;
  int32 total_count = 3;
  int32 total_pages = 4;
}

message ListAllLoansRequest {
  int32 page_size = 1;
  string page_token = 2;
}

message ListAllLoansResponse {
  repeated Loan loans = 1;
  string next_page_token = 2;
}

// Loans for people, through the gateway.
service LoanService {
  // The caller's own: the token names the member, so no request names one.
  rpc BorrowBook(BorrowBookRequest) returns (Loan);
  rpc ReturnBook(ReturnBookRequest) returns (Loan);
  rpc ListLoans(ListLoansRequest) returns (ListLoansResponse);

  // Administrators: every member's loans.
  rpc ListAllLoans(ListAllLoansRequest) returns (ListAllLoansResponse);
}
```

- The file and package are named as [naming](../SKILL.md#naming) gives them. Generated types take the package as a prefix: `Bookshelf_Loans_V1_Loan`, `Bookshelf_Loans_V1_LoanService`.
- Comments in the contract say who calls each group of RPCs and what a request may name.
- Fields are snake_case. An enum's values carry its name as a prefix, and value 0 is `…_UNSPECIFIED`, which a receiver refuses.
- Ids are UUID strings, lowercase as the **code-style** skill's types and values give them; instants `google.protobuf.Timestamp`, nothing `google.protobuf.Empty`. A scalar the domain may lack is `optional` (`optional string email`), read with its `has…` property; an empty string never stands for absence. Only a closed set is a proto enum; an open set, such as `UserRole`, is its raw `string`.
- A list that can grow large pages from its first version, by key or by page number ([lists and pages](#lists-and-pages)).
- A field number is never reused or renumbered; a removed field's number and name are `reserved`. An incompatible change is a new `v2` package beside `v1` until no caller uses `v1`. Before a contract's first deploy it changes in place, with no `v2`, as a major release of `<project>-protos`.
- Contracts release before the services that implement or call them (the **architecture** skill's project's core package). A service that serves a new RPC or field deploys before any caller or gateway route that uses it, and never removes an RPC a deployed caller still uses.

## A service's gRPC services

Each proto service is one struct in XGRPC, conforming to the generated `SimpleServiceProtocol` and holding a use case per RPC:

```swift
import Authentication
import BookshelfAuthentication
package import GRPCCore
package import LoansCore
package import LoansProtos
import OperationContext
package import SwiftProtobuf

/// Loans for people, through the gateway, grouped as the contract groups them.
///
/// The bearer interceptor identifies the caller when a token is present, and the settings
/// interceptor binds the tenant; each handler requires what its group needs.
package struct LoanService: Bookshelf_Loans_V1_LoanService.SimpleServiceProtocol {
    private let borrowBookUseCase: any BorrowBookUseCaseProtocol
    private let returnBookUseCase: any ReturnBookUseCaseProtocol
    private let listLoansUseCase: any ListLoansUseCaseProtocol
    private let listAllLoansUseCase: any ListAllLoansUseCaseProtocol

    package init(…) {
        …
    }

    // MARK: - The caller's own

    package func borrowBook(…) async throws -> Bookshelf_Loans_V1_Loan { … }
    package func returnBook(…) async throws -> Bookshelf_Loans_V1_Loan { … }
    package func listLoans(…) async throws -> Bookshelf_Loans_V1_ListLoansResponse { … }

    // MARK: - Administrators

    package func listAllLoans(…) async throws -> Bookshelf_Loans_V1_ListAllLoansResponse { … }

    // MARK: - Caller

    /// The interceptor identifies a user without requiring one; the caller's own and
    /// administrators' RPCs require one.
    private func requireUser() throws -> UserIdentity {
        guard let user = OperationContext.current.user else {
            throw RPCError(code: .unauthenticated, message: "Authentication is required.")
        }

        return user.identity
    }
}
```

- `SimpleServiceProtocol` gives each handler its messages; `ServiceProtocol` is only for a handler that reads request metadata or sets response metadata. A response-streaming handler runs after the interceptors have returned, so nothing they bound is visible in it: an RPC that needs the caller or the tenant answers with one message.
- `XService` and `XInternalService` are separate structs ([an internal service](#an-internal-service)).
- The service holds use cases only: no repositories, ports, databases or rules.
- A role's RPCs get a `// MARK: -` of their own, as the contract groups them (`// MARK: - Librarians`); the role itself is the use case's to check (the **architecture** skill's authorization).

## An internal service

`XInternalService` holds the use cases other processes call. Catalog's, which Loans' `GRPCCatalogClient` reaches:

```swift
/// Books for other services and workers, admitted by their certificates.
package struct BookInternalService: Bookshelf_Catalog_V1_BookInternalService.SimpleServiceProtocol {
    private let getBookUseCase: any GetBookUseCaseProtocol

    package init(getBookUseCase: any GetBookUseCaseProtocol) {
        self.getBookUseCase = getBookUseCase
    }

    package func getBook(
        request: Bookshelf_Catalog_V1_GetBookRequest,
        context: ServerContext
    ) async throws -> Bookshelf_Catalog_V1_Book {
        let input = try GetBookUseCaseInput(request)

        do {
            let book = try await getBookUseCase(input: input)
            return Bookshelf_Catalog_V1_Book(book)
        } catch {
            switch error {
            case .bookNotFound:
                throw RPCError(code: .notFound, message: "The book was not found.")
            case .unknown:
                throw RPCError(code: .internalError, message: "The book could not be read.")
            }
        }
    }
}
```

- A handler requires no caller: mutual TLS proved the calling process, and no bearer or settings interceptor runs on its descriptor ([interceptors](transport.md#interceptors)).
- Its use cases take no `subject:`. One that acts for a user takes the user's id in its input, as Identity's `GetMember` takes `user_id` (the **architecture** skill's authorization).
- The server registers it beside `XService`: `services: [bookService, bookInternalService, healthService]`.

## Lists and pages

A list that can grow large pages; one a rule keeps small, such as a member's active loans, comes back whole. Paging is part of a list's first version, since paging added later silently cuts old clients' lists short. A paged list reads newest first by id, which `uuidv7()` orders by creation, in one of two ways:

| Paging | For | Request | Response metadata | Repository read |
|---|---|---|---|---|
| By page number | Simple lists a client steps through by number: a member's own loans (`ListLoans`) | `page_size`, `page` | `page_info`: page, page size, total count, total pages | `loans(userID:page:pageSize:)` → `Page<Loan>` |
| By key | Large or fast-growing lists: every member's loans (`ListAllLoans`) | `page_size`, `page_token` | `next_page_token`, empty after the last page | `loans(pageToken:pageSize:)` → `KeyedPage<Loan>` |

- By page number, pages count from 1.
- By key, the token is the page's last id, opaque to clients. A page carries a token only when another page follows.
- `page_size` 0 asks for the service's default and more than its maximum gets the maximum, both constants in `PageSize.swift` (the **architecture** skill's folders); `page` 0, a field the client left out, asks for the first page. A negative size or page, or a token the service didn't issue, is `invalidArgument`.
- A list the client orders reads `order_by` into a Core enum in its conversion, and the statement maps the enum (the **persistence** skill's paged statements).
- The input carries what the repository's read takes, the use case returns the repository's page, and the response conversion copies its metadata (the **persistence** skill's paged statements):

```swift
extension Bookshelf_Loans_V1_ListLoansResponse {
    init(_ page: Page<Loan>) {
        self.init()
        self.loans = page.items.map(Bookshelf_Loans_V1_Loan.init)
        self.pageInfo = Bookshelf_Loans_V1_PageInfo(page)
    }
}

extension Bookshelf_Loans_V1_ListAllLoansResponse {
    init(_ page: KeyedPage<Loan>) {
        self.init()
        self.loans = page.items.map(Bookshelf_Loans_V1_Loan.init)
        if let nextPageToken = page.nextPageToken {
            self.nextPageToken = nextPageToken.uuidString.lowercased()
        }
    }
}
```

## Status codes

| The use case's case | Status |
|---|---|
| Malformed or invalid input (`invalidIdempotencyKey`) | `invalidArgument` |
| The request's own proof fails (`credentialsRejected`) | `unauthenticated` |
| What the request names doesn't exist (`…NotFound`) | `notFound` |
| What the request creates, or asks for a second time, exists (`duplicate…`, `alreadyBorrowed`) | `alreadyExists` |
| The resource changed since the caller read it (`versionConflict`) | `aborted` |
| The resource's state refuses it, whoever asks (`loanLimitReached`, `alreadyReturned`) | `failedPrecondition` |
| An idempotency key reused with another request (`idempotencyConflict`) | `failedPrecondition`, with the `ErrorInfo` reason `IDEMPOTENCY_KEY_REUSED` |
| Who the caller is refuses it (`forbidden`) | `permissionDenied` |
| An attempt limit refuses it (`tooManyAttempts`) | `resourceExhausted` |
| A dependency is down (`…Unavailable`) | `unavailable` |
| `unknown` | `internalError` |

A refusal that turns on who the caller is, such as approving a request the caller made, is `permissionDenied` even when it reads the resource; one that turns on the resource's state alone is `failedPrecondition`. A missing caller is `unauthenticated`, from `requireUser()`. A message is one sentence for the client, ending in a period, naming nothing internal.

A case with an `ErrorInfo` reason throws grpc-swift-protobuf's `GoogleRPCStatus`, its detail `.errorInfo(reason:domain:)` in the project's domain, `bookshelf`, as AIP-193's richer error model gives it ([a handler](handlers.md#a-handler)): the gateway answers the reason with an HTTP status no code carries (the **hummingbird** skill's errors).
