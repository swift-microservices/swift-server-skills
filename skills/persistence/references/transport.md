# Transport

How a service's processes connect to Postgres and Valkey: how each role logs in, pools and timeouts, and Valkey's client, its TLS and its user. The certificate authority and what each hop proves are the **security** skill's.

## Postgres logins

How each role logs in, the TLS mode, and the rest of a service's Postgres setup are questions the plan puts to the user, with no default and no recommendation (the **architecture** skill's plan). The skill assumes none of them:

- `<Project>Persistence`'s reader, `PostgresClient.Configuration(config:role:)`, takes what the answer needs, such as a certificate reloader or a password's file, and every role's client is built through it ([connections and timeouts](#connections-and-timeouts)).
- Only `migrate` and `build-indexes` log in as the owner, so no process that serves requests or runs activities holds the owner's credentials.
- Before the service first deploys, the deployment creates the database, its owner and each of the service's roles, each logging in as the answer sets, and provides the server's side of the answer. The service names them ([naming](../SKILL.md#naming)) and its migrations grant each role its privileges ([migrations](postgres.md#migrations)), so `migrate` holds only the owner's login.
- On an instance several services share (the **architecture** skill's data placement), the deployment revokes `CONNECT` on each service's database from `PUBLIC` and grants it to the service's own roles: Postgres lets every role connect to a new database, so another service's leaked login would otherwise reach it.

## A module's data

In a modular monolith every module's data is on one instance, in a database or a schema of its own, as the plan answers (the **architecture** skill's monolith). A module's owner, roles, scopes, statements, policies and migrations are a service's under both, but for its grants, which the deployment makes:

- With a database per module, it creates each module's database as it does a service's on a shared instance ([Postgres logins](#postgres-logins)); with a schema per module, one database for the backend.
- Under both, it creates in the module's database a schema named for the module (`loans`), owned by the module's owner, and revokes the `public` schema from `PUBLIC`. It sets the `search_path` of that owner and of each of the module's roles to the module's schema alone.
- It grants each runtime role usage of the schema and, through the owner's default privileges in it, what a service's grant migrations grant ([migrations](postgres.md#migrations)), so a module has no grant migrations.
- So no statement, policy or migration names a schema: a role's unqualified `loans` is its own module's table, each module's migrations keep their history in its schema, and a role has no usage of another module's schema.
- A process holds a pool per module and role, and every replica's pools together stay within the instance's connections ([connections and timeouts](#connections-and-timeouts)).

## Connections and timeouts

Every role's `PostgresClient` is built from `<Project>Persistence`'s reader, `PostgresClient.Configuration(config:role:)`, which logs in as the plan's answer sets ([Postgres logins](#postgres-logins)):

- Each role's pool is bounded, and the pools of every process on one instance stay within its `max_connections`.
- A role that serves requests or runs activities starts each connection with `statement_timeout` and `idle_in_transaction_session_timeout`, so a slow statement fails before the caller's deadline and a stalled transaction releases its locks. The owner sets only `lock_timeout`, so a migration waits a bounded time for a table's lock, then runs as long as it needs.

## Valkey

- The executable builds one `ValkeyClient`, from `ValkeyClientConfiguration(configReader:)`, which leaves TLS off and connects unauthenticated, so the root reads it into a `var`, sets `tls` from the environment's trust roots and `authentication` to the service's ACL user and the password its reader loads from `authentication.passwordPath`, before building the client (the **security** skill's trust model).
- Each service has its own Valkey ACL user, named for it, whose key pattern is the service's prefix (`~identity:*`), so a service whose password leaks exposes no other service's keys. The deployment creates the users; the service names them in its defaults.
