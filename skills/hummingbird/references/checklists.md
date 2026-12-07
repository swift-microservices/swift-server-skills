# Checklists

One checklist per task. The skill's [Instructions](../SKILL.md#instructions) say when each runs and how to copy it. In a modular monolith each line follows [monolith.md](monolith.md): `GatewayHTTP` is a target of the one package, served by the monolith's `serve`, and with direct calls a route calls a use case in place of an RPC.

## Add the gateway

```
- [ ] Package <project>-gateway (the architecture skill's gateway package)
- [ ] GatewayHTTP: openapi.yaml, the request contexts and the router (gateway.md#openapi-types, gateway.md#request-contexts-and-tiers, gateway.md#the-router), then Add a route for each route
- [ ] Gateway: its command and Serve root (transport.md#the-gateways-root)
- [ ] Run the delivery skill's Set up CI/CD, as a service
- [ ] The delivery skill's Verify
```

## Add a route

```
- [ ] openapi.yaml first: the operation, its schemas and its errors (gateway.md#openapi-types)
- [ ] The route in its tier (gateway.md#request-contexts-and-tiers); its controller, conversions and errors (gateway.md#controllers, gateway.md#conversions, gateway.md#errors)
- [ ] A change that breaks a client only as gateway.md#versions allows
- [ ] It deploys after the service whose RPC it calls (the grpc skill's contracts in the protos package)
- [ ] GatewayHTTPTests over mocks (the testing skill)
- [ ] The delivery skill's Verify
```
