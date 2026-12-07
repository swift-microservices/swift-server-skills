# Transport

How a service's processes connect to Postgres and Valkey: how each role logs in, its pool, and Valkey's client, its TLS and its user. The certificate authority and what each hop proves are the **security** skill's.

## Postgres logins

How each role logs in, the TLS mode, and the rest of a service's Postgres setup are questions the plan puts to the user, with no default and no recommendation (the **architecture** skill's plan):

- `<Project>Persistence`'s reader, `PostgresClient.Configuration(config:role:)`, takes what the answer needs, such as a certificate reloader or a password's file, and every role's client is built through it.
- Only `migrate` and `build-indexes` log in as the owner, so no process that serves requests or runs activities holds the owner's credentials.
- Before the service first deploys, the deployment creates the database, its owner and each of the service's roles, each logging in as the answer sets, and provides the server's side of the answer. The service names them ([naming](../SKILL.md#naming)) and its migrations grant each role its privileges ([migrations](postgres.md#migrations)), so the owner's login is all `migrate` needs.
- On an instance several services share (the **architecture** skill's data placement), the deployment revokes `CONNECT` on each service's database from `PUBLIC` and grants it to the service's own roles: Postgres lets every role connect to a new database, so another service's leaked login would otherwise reach it.

## A module's data

In a modular monolith every module's data is on one instance, in a database or a schema of its own, as the plan answers (the **architecture** skill's monolith). A module's owner, roles, scopes, statements, policies and migrations are a service's under both, but for its grants, which the deployment makes:

- With a database per module, it creates each module's database as it does a service's on a shared instance ([Postgres logins](#postgres-logins)); with a schema per module, one database for the backend.
- Under both, it creates in the module's database a schema named for the module (`loans`), owned by the module's owner, and revokes the `public` schema from `PUBLIC`. It sets the `search_path` of that owner and of each of the module's roles to the module's schema alone.
- It grants each runtime role usage of the schema and, through the owner's default privileges in it, what a service's grant migrations grant ([migrations](postgres.md#migrations)), so a module has no grant migrations.
- So no statement, policy or migration names a schema: a role's unqualified `loans` is its own module's table, each module's migrations keep their history in its schema, and a role has no usage of another module's schema.
- A process holds a pool per module and role ([connections](#connections)).

## Connections

Each role's pool is bounded, and the pools of every process on one instance stay within its `max_connections`.

## Valkey

- The executable builds one `ValkeyClient` from its own reader, `ValkeyClientConfiguration(config:)` in `Configuration/ValkeyClientConfiguration+ConfigReader.swift`, over the `valkey` scope. It starts from valkey-swift's `ValkeyClientConfiguration(configReader:)`, then sets TLS against the trust roots at `tls.trustRootsPath`, verifying the server as `host`, and the service's ACL user, `authentication.username`, with the password in the file at `authentication.passwordPath`; all four keys are required (the **security** skill's trust model).
- Each service has its own Valkey ACL user, named for it, whose key pattern is the service's prefix (`~identity:*`), so a service whose password leaks exposes no other service's keys. The deployment creates the users; the service names them in its defaults.
