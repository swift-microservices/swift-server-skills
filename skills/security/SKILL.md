---
name: security
description: Secures connections between Swift services. Use when setting up TLS or mTLS, a certificate authority, certificates and their reloading, which processes may call an internal RPC, secrets mounted as files, or reviewing what each hop proves. Builds on swift-nio-ssl and swift-nio-extras' certificate reloader, with a private authority per environment. Not for users' sign-in or tokens. Applies even when the user only says TLS, certificates or secrets.
---

# Security

## Purpose

Decides who proves what on each hop between a backend's processes, and how: the trust model, mutual TLS against a private certificate authority per environment, each process's certificate and its reloading, `<Project>Transport`'s TLS and mTLS readers, which processes may call an internal RPC, and secrets as mounted files. How each technology's client applies it is that skill's `transport.md`; how users are known and admitted is the **authentication** skill's.

## Examples

Examples are Bookshelf's, the lending library the **architecture** skill's Examples describe: the identities `loans` and `loans-worker` in their certificates, Catalog's `GetBook`, whose callers are `loans` and `loans-worker`, and `BookshelfTransport`'s readers in `bookshelf-core`.

## The trust model

| Hop | Transport | Proves |
|---|---|---|
| Client to the edge | TLS | The edge to the client |
| Edge to the gateway | TLS between proxies, as the deployment chooses; plain HTTP on the gateway's private interface | Nothing more: the gateway trusts its private network for this hop only |
| Gateway to a service's `XService` | gRPC over mTLS, with the caller's token | Both processes by certificate; the user by the token, verified again by the service |
| A service or worker to another's `XInternalService` | gRPC over mTLS | Both processes by certificate; the request names the user it acts for |
| A process to Temporal | As the plan's answer sets (the **temporal** skill's connecting) | The process, admitted to its service's namespace only |
| A process to Postgres | As the plan's answers set (the **persistence** skill's Postgres logins) | The process, as one of its service's roles |
| A process to Valkey | TLS, required, against the environment's authority, as its service's ACL user (`authentication.*`; the **persistence** skill's transport) | The server by certificate; the process by its password, admitted to its service's keys only |
| A worker to Kafka | TLS, required, against the environment's authority, as its service's Kafka user, by SCRAM-SHA-512 (`kafka.authentication.*`; the **events** skill's transport) | The server by certificate; the process by its password, admitted to write its service's topics and read the ones the plan lists for it |
| Inside the database | Row-level security | The tenant, by the setting bound to the transaction |

## Mutual TLS

Every gRPC connection is mutual TLS against a private certificate authority per environment. Valkey and Kafka connections are TLS against that authority, with a password proving the process. Temporal and Postgres connect as the plan's answers set (the **temporal** and **persistence** skills' transport). Each process has a certificate and key, mounted read-only at configured paths, whose DNS names cover the hosts its clients dial and include its identity: `<x>` for the serve process and `<x>-worker` for the worker (`loans`, `loans-worker`).

- `<Project>Transport`'s readers build every gRPC transport's mTLS, and a `TimedCertificateReloader` per certificate pair reloads it from disk as the deployment renews it ([the readers](references/mutual-tls.md#the-readers)).
- An internal RPC admits only the processes the plan lists as its callers, by their certificates' DNS names, through `<Project>Transport`'s `InternalCallerInterceptor` ([internal callers](references/mutual-tls.md#internal-callers)).

## Secrets

- A secret, such as a password, an API key or a private key, reaches the process as a file the deployment mounts, never in an image or a repository.
- An environment variable holds a secret only on a platform that can deliver it no other way, recorded under the plan's Decisions with the exposure it accepts: `docker inspect` and `/proc/<pid>/environ` show it to anyone who can read the container's configuration.
- Its configuration key is the file's path, named for the secret with `Path` (`jwt.privateKeyPath`, `resend.apiKeyPath`, `valkey.authentication.passwordPath`), and the reader that needs the secret loads the file (the **configuration** skill). A secret from an environment variable takes the key without `Path` (`jwt.privateKey`), read as a secret. The value never reaches a log line.

## Troubleshooting

- An internal RPC the callers map doesn't list admits every process with a certificate, so a new internal RPC lists its callers in the change that adds it ([internal callers](references/mutual-tls.md#internal-callers)).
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
| [mutual-tls.md](references/mutual-tls.md) | `<Project>Transport`'s TLS and mTLS readers, the certificate reloader, trust roots, `InternalCallerInterceptor` and its callers |

## Instructions

Copy the checklist below into the response, with the **delivery** skill's Verify lines in place of its final item, and tick each item as it's done. Before the first item, load each sibling skill the checklist names, since its rules aren't in this skill. The **architecture** skill's Start a project, the **delivery** skill's Prepare for production, and each skill's transport lines name this skill; a new process, or a change to what one presents or admits, runs the checklist below. The `.md` files a checklist names are in `references/`.

### Secure a process

A new process, its certificate, the internal RPCs it calls, or a secret it reads.

```
- [ ] What each of its hops proves, from the trust model (the trust model)
- [ ] Its certificate and key from the environment's authority, its identity among the DNS names; a development authority for local runs (mutual TLS)
- [ ] Its gRPC servers and clients over mTLS from <Project>Transport's readers, the reloader in the ServiceGroup (mutual-tls.md#the-readers; the executable skill's ServiceGroup)
- [ ] Each internal RPC it calls lists its identity among the callers, in the change that adds the call (mutual-tls.md#internal-callers)
- [ ] Each secret it reads is a mounted file, its key the file's path (secrets; the configuration skill)
- [ ] The delivery skill's Verify
```
