---
name: security
description: Secures connections between Swift services. Use when setting up TLS or mTLS, a certificate authority, certificates and their reloading, secrets mounted as files, or reviewing what each hop proves. Builds on swift-nio-ssl and swift-nio-extras' certificate reloader, with a private authority per environment. Not for users' sign-in or tokens. Applies even when the user only says TLS, certificates or secrets.
---

# Security

## Purpose

Decides who proves what on each hop between a backend's processes, and how: the trust model, mutual TLS against a private certificate authority per environment, each process's certificate and its reloading, `<Project>Transport`'s TLS and mTLS readers, and secrets as mounted files. How each technology's client applies it is that skill's `transport.md`; how users are known and admitted is the **authentication** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: the identities `loans` and `loans-worker` in their certificates, and `BookshelfTransport`'s readers in `bookshelf-core`.

## The trust model

| Hop | Transport | Proves |
|---|---|---|
| Client to the edge | TLS | The edge to the client |
| Edge to the gateway | TLS between proxies, as the deployment chooses; plain HTTP on the gateway's private interface | Nothing more: the gateway trusts its private network for this hop only |
| Gateway to a service's `XService` | gRPC over mTLS, with the caller's token | Both processes by certificate; the user by the token, verified again by the service |
| A service or worker to another's `XInternalService` | gRPC over mTLS | Both processes by certificate; the request names the user it acts for |
| A module to another, in a modular monolith | In process (the **architecture** skill's how modules talk) | Nothing: only the process's own code reaches a module; the user by the token `GatewayHTTP` verified, and each module again over in-process gRPC. `serve` holds every module's logins and the issuer's signing key, where the gateway holds none, so a module's roles confine a mistake, never code running in the process |
| A process to Temporal | As the plan's answer sets (the **temporal** skill's connecting) | The process, admitted to its own namespace only |
| A process to Postgres | As the plan's answers set (the **persistence** skill's Postgres logins) | The process, as one of its service's roles |
| A process to Valkey | TLS, required, against the environment's authority, as its service's ACL user (`authentication.*`; the **persistence** skill's transport) | The server by certificate; the process by its password, admitted to its service's keys only |
| A worker to Kafka, on the Kafka driver | TLS, required, against the environment's authority, as its service's Kafka user, by SCRAM-SHA-512 (`kafka.authentication.*`; the **events** skill's transport) | The server by certificate; the process by its password, admitted to write its service's topics and read the ones the plan lists for it |
| Inside the database | Row-level security | The tenant, by the setting bound to the transaction |

## Mutual TLS

Every gRPC connection between processes is mutual TLS against a private certificate authority per environment. Valkey and Kafka connections are TLS against that authority, with a password proving the process. Temporal and Postgres connect as the plan's answers set (the **temporal** and **persistence** skills' transport). Each process has a certificate and key, mounted read-only at configured paths, whose DNS names cover the hosts its clients dial and include its identity: `<x>` for the serve process and `<x>-worker` for the worker (`loans`, `loans-worker`).

- `<Project>Transport`'s readers build every gRPC transport's mTLS, and a `TimedCertificateReloader` per certificate pair reloads it from disk as the deployment renews it ([the readers](references/mutual-tls.md#the-readers)).
- Between processes the certificate is the whole admission: every process the environment's authority signed may call any `XInternalService` RPC ([the readers](references/mutual-tls.md#the-readers)).

## Secrets

- A secret, such as a password, an API key or a private key, reaches the process as a file the deployment mounts, never in an image or a repository.
- An environment variable holds a secret only on a platform that can deliver it no other way, recorded under the plan's Decisions with the exposure it accepts: `docker inspect` and `/proc/<pid>/environ` show it to anyone who can read the container's configuration.
- Its configuration key is the file's path, named for the secret with `Path` (`jwt.privateKeyPath`, `resend.apiKeyPath`, `valkey.authentication.passwordPath`), and the reader that needs the secret loads the file (the **configuration** skill). A secret from an environment variable takes the key without `Path` (`jwt.privateKey`), read as a secret. The value never reaches a log line.

## Troubleshooting

- A server that never bounds a connection's age keeps a renewed certificate out of its long-lived connections (the **grpc** skill's transports).

## Prerequisites

- A private certificate authority per environment, and a certificate and key per process whose DNS names include its identity; a local run uses a development authority ([mutual TLS](#mutual-tls)).
- The **executable** skill, whose composition roots build what this skill describes; the **configuration** skill, whose readers load its files; and the **code-style** skill, which every file in `Sources/` follows.

## Available Scripts

None of its own: the **delivery** skill's Verify, with the **architecture** skill's `scripts/check_boundaries.sh`, checks what this skill's code must pass.

## Limitations

- Issuing and renewing certificates, and the edge proxy, are the deployment's; this skill fixes what each process presents and checks.

## References

Read a reference only when the task reaches its row or a checklist names it.

| Reference | Read when |
|---|---|
| [checklists.md](references/checklists.md) | Every task: its checklist, copied before the first item |
| [mutual-tls.md](references/mutual-tls.md) | `<Project>Transport`'s TLS and mTLS readers, the certificate reloader and trust roots |

## Instructions

Copy the task's checklist from [checklists.md](references/checklists.md) into the response before its first item, with the **delivery** skill's Verify lines in place of its final item, tick each item as it's done, and end the final response with it. Before the first item, load the **architecture**, **code-style** and **delivery** skills, which Verify names; load each other sibling skill a line names as that line starts, since its rules aren't in this skill. A line that runs another skill's checklist copies that checklist in under itself, leaves its Verify to the final item, and is ticked once its items are. After the conversation is compacted, load this skill and the current line's skills again, since compaction keeps only the skills loaded last. The **executable** skill's Add the executable runs Secure a process, as does a new process or a change to what one presents; the **architecture** skill's Start a project, the **delivery** skill's Prepare for production and each skill's transport lines name this skill. The `.md` files a checklist names are in `references/`.

| Checklist | When |
|---|---|
| [Secure a process](references/checklists.md#secure-a-process) | A new process, its certificate, or a secret it reads |
