# Checklists

Each task's checklist, which the agent copies into its response as [the instructions](../SKILL.md#instructions) give. The `.md` files a checklist names are references beside this one.

## Add the gateway

```
- [ ] Package <project>-gateway (the architecture skill's gateway package)
- [ ] GatewayHTTP: openapi.yaml first, then each route's tier, controller, conversions and errors (gateway.md)
- [ ] Gateway: its command and Serve root (the architecture skill's gateway's root)
- [ ] GatewayHTTPTests over mocks
- [ ] The delivery skill's Set up CI/CD, as a service
- [ ] The architecture skill's Verify
```
