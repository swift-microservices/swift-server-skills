# Credentials

What a person proves and how Identity keeps it. Signing in, refreshing and signing out run on the identity role; what a signed-in user does to their own credentials runs on the app role, as them.

## Contents
- Passwords
- Sessions
- Registration
- Password reset
- Attempt limits
- Answers that reveal nothing

## Passwords

- `Password(rawValue:)` checks a new password: a minimum length, and at most 72 bytes.
- `PasswordHasher` is a port, which `IdentityBcrypt` implements over `HummingbirdBcrypt`, on `NIOThreadPool`, at a cost of 12 from configuration.
- A hash takes a good part of a second, so it's made before the transaction, and before a workflow starts, whose input carries the hash.
- A change proves the current password and hashes the new one, then in one transaction sets it and ends every session. A notice to the account's address follows the commit.

## Sessions

- Signing in finds the account by its address (`FindUserByEmail`), verifies the password (`VerifyPassword`), then creates the session and its first refresh token in one transaction.
- Every random token is an `OpaqueToken`: 32 bytes as base64url, with the digest the table stores and finds it by.
- Refreshing is `SKILL.md`'s example. Signing out deletes the session, and its tokens with it.

## Registration

Registration writes into two modules, so it's `RegistrationWorkflow` in `Workflows`: it emails a link, waits for it, creates the user in `Users`, sets the password in `Identity`, and welcomes them. No account exists until the address is proved. The run's id is the address's SHA-256, and a newer registration replaces the older run.

## Password reset

`PasswordResetWorkflow`, one run per account, emails a short code and waits until it expires:

- The right code sets the password and ends every session. A wrong one spends an attempt, and with none left the run refuses every code until it expires.
- A request while one is waiting joins it, so asking again buys no more guesses.
- The **temporal** skill's workflow that waits is this one.

## Attempt limits

- A short code's attempts are counted by the workflow that issued it, up to its policy's limit.
- Requests per IP address are the edge's to limit.
- Failed sign-ins per account, where the plan asks for a limit, are counted in Valkey for a window, and refused before the password is checked (the **persistence** skill's Valkey).

## Answers that reveal nothing

- An unknown address, an account with no password and a wrong password are one answer, `invalidCredentials`.
- Asking to reset an unknown address's password succeeds and sends nothing.
- Registering a taken address is the exception: it answers `409`, so a person learns at once that they have an account.
