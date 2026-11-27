# Transport

How the gateway listens behind the edge, and how it reaches the services it calls. The authority and what each hop proves are the **security** skill's.

## Upstream clients

The executable builds one `GRPCClient` per upstream service over mTLS, its transport built like any client's (the **grpc** skill's transports), with `ClientOTelTracingInterceptor` first (the **architecture** skill's observability) and `BearerPropagationInterceptor` applied to the descriptors the gateway calls (the **architecture** skill's gateway's root).

- Propagation presents the caller's original token, as `BearerAuthenticationMiddleware` bound it, when a route identified a caller; a public route's call goes upstream anonymously.

## The edge

- Clients reach the gateway over TLS, terminated by the edge in front of it (a CDN or reverse proxy). The gateway listens for plain HTTP on its private interface; it never configures TLS for clients.
- Limits per client address are the edge proxy's, before a request reaches the gateway; limits per account are the owning service's.
- CORS is the gateway's, in `CORSMiddleware` first on the router, allowing the headers clients send, `Idempotency-Key` and `If-Match` among them, and exposing the ones they read, such as `ETag`. The API authenticates by bearer token alone, never a cookie, so it allows no credentials.
