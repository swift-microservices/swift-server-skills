# Credentials

What a user proves and how Identity keeps it: passwords and their hashing, the secrets Identity issues, reset codes, the limits on guessing either, and answers that never reveal whether an account exists.

## Contents
- Passwords
- Secrets a service issues
- Reset codes
- Attempt limits
- Answers that reveal nothing

## Passwords

- Passwords are hashed with bcrypt in a provider target (`IdentityBcrypt`'s `BcryptPasswordHasher`, over `HummingbirdBcrypt`), behind Core's `PasswordHasher` port, off the cooperative pool (the **code-style** skill's concurrency).
- bcrypt is the stack's maintained password hasher, and OWASP's password storage accepts it at this cost and limit; another algorithm is another provider target behind the same port.
- The cost is a policy value, `PasswordPolicy.bcryptCost` (12), raised as hardware gets faster.
- A password longer than 72 bytes of UTF-8 is refused as `invalidPassword` (`PasswordPolicy.maximumByteCount`): bcrypt ignores every byte after the 72nd, so two passwords that share their first 72 bytes would both sign in. The limit counts bytes, not characters.

## Secrets a service issues

Secrets a service issues, such as Identity's refresh tokens and reset codes, are random. Postgres and Valkey store their SHA-256 digest (`Crypto`), never the secret, Valkey with its expiry, so a leaked table or key holds nothing that signs in.

## Reset codes

A reset code lives in Valkey from the moment it's sent until it's redeemed or expires, keyed by its user and stored as its digest (the **persistence** skill's Valkey, whose example it is). Its redemption names the address it was sent to, so the user's failures are counted before the code is checked ([attempt limits](#attempt-limits)).

## Attempt limits

A request that proves a secret someone could guess, signing in with a password or redeeming a reset code, is limited per account: Identity counts the account's failures in Valkey and refuses once the policy's limit is reached, before checking the secret.

- The count is an XValkey repository behind a Core port, keyed by the account's id: `SignInFailureRepository` (`identity:sign-in-failures:<user id>`) and `ResetCodeFailureRepository` (`identity:reset-code-failures:<user id>`), each with `failures(userID:)`, `recordFailure(userID:window:)`, which increments and sets the window's expiry on the first failure, and `clear(userID:)` after a success.
- So the account is known before the secret is checked: a sign-in names its address, and a reset code's redemption names the address it was sent to. An unknown address counts nothing and answers as a wrong secret does ([answers that reveal nothing](#answers-that-reveal-nothing)).
- The limit and its window are policy values the use case takes.
- The use case's case is `tooManyAttempts` (the **grpc** skill's status codes).
- Unlike a cache's read, a failed read of the count fails the request: a limit that Valkey's outage turned off would let guessing through.
- Limits per address, against many accounts at once, are the edge's (the **hummingbird** skill's edge).

## Answers that reveal nothing

- An anonymous RPC that could confirm whether an account exists answers the same either way: a password reset for an unknown address succeeds and sends nothing.
- Registration is the one exception: an address already registered answers `duplicateEmail` as `alreadyExists`, so sign-up stays one step, at the cost of revealing which addresses are registered.
