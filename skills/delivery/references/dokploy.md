# Delivery to Dokploy

How a service meets [the deployment contract](../SKILL.md#the-deployment-contract) on Dokploy, which runs each environment on Docker Swarm.

## Applications

An environment runs a service's image as one Dokploy application per command (the **executable** skill's commands): `loans migrate`, `loans serve` and `loans worker run`, and one application for the gateway.

- `deploy_dokploy.yml` deploys them in `application_ids`' order, and `run_to_completion_application_ids` lists `loans migrate`, the one that runs to completion.
- The migrate application's Swarm settings in Dokploy give it a restart policy whose condition is `none` and an update config whose failure action is `continue`.
- An application spread across Swarm nodes keeps a replica on the server Dokploy deploys it from, where the deploy reads its containers.
- A client's host is its upstream's `tasks.<service>`, which resolves to every replica (the **grpc** skill's transports).

## Staging and production

Loans' `main.yml`, as `swift-microservices/ci`'s [README](https://github.com/swift-microservices/ci#readme) gives it, adds this job after its `service` job:

```yaml
  staging:
    name: Staging
    needs: [service]
    permissions:
      contents: read
      deployments: write
    uses: swift-microservices/ci/.github/workflows/deploy_dokploy.yml@<commit>  # <release>
    with:
      environment: staging
      image: ${{ needs.service.outputs.image }}
      application_ids: '["<loans migrate>", "<loans serve>", "<loans worker>"]'
      run_to_completion_application_ids: '["<loans migrate>"]'
    secrets:
      DOKPLOY_URL: ${{ secrets.DOKPLOY_URL }}
      DOKPLOY_TOKEN: ${{ secrets.DOKPLOY_TOKEN }}
```

- `deploy.yml`, the CI workflow that README gives for deploying production by hand, has a `production` job with the same `permissions`, which calls `deploy_dokploy.yml` with `environment: production`, `promote_from: staging`, `commit: ${{ inputs.commit }}`, production's `application_ids` and `run_to_completion_application_ids`, and the Dokploy secrets.
- Secrets: `DOKPLOY_URL` and `DOKPLOY_TOKEN`, both GitHub secrets. The token is a Dokploy API key that can read, update and deploy the service's applications and read their containers.
