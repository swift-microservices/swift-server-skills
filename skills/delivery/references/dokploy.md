# Dokploy

How a backend's deployment runs on Dokploy, one application per command in each environment.

## Applications

- `migrate`, `worker run` and `serve` are three applications of the same image, each with its command and only its own settings.
- `migrate`'s Swarm settings give it a restart policy whose condition is `none` and an update config whose failure action is `continue`, since it exits.
- An application spread across nodes keeps a replica on the server Dokploy deploys from, where the deploy reads its containers.

## Staging

`ci.yml` deploys each push to `main`, after its `ci` job:

```yaml
  staging:
    name: Staging
    needs: [ci]
    if: github.event_name == 'push'
    permissions:
      contents: read
      deployments: write
    uses: swift-microservices/ci/.github/workflows/deploy_dokploy.yml@<commit>  # <release>
    with:
      environment: staging
      image: ${{ needs.ci.outputs.image }}
      # migrate, worker run, serve
      application_ids: '["<migrate>", "<worker>", "<serve>"]'
      run_to_completion_application_ids: '["<migrate>"]'
    secrets:
      DOKPLOY_URL: ${{ secrets.DOKPLOY_URL }}
      DOKPLOY_TOKEN: ${{ secrets.DOKPLOY_TOKEN }}
```

## Production

`deploy.yml` runs by hand and calls the same workflow with `environment: production`, `promote_from: staging`, `commit: ${{ inputs.commit }}` and production's applications. An older commit rolls back.

`DOKPLOY_TOKEN` is an API key that can read, update and deploy these applications and read their containers.
