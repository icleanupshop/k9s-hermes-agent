# k9s-hermes-agent

A self-contained [Nous Research Hermes Agent](https://github.com/NousResearch/hermes-agent) image for Kubernetes. The image wraps the official multi-architecture release `v0.23.3`, pinned by manifest digest, and runs the messaging gateway by default.

## Build

```bash
docker build -t k9s-hermes-agent:v0.23.3 .
```

## Configure

Copy the example environment file and add credentials for one model provider and, optionally, a messaging platform:

```bash
cp .env.example .env
```

At minimum, configure a supported provider such as `OPENROUTER_API_KEY`, `ANTHROPIC_API_KEY`, `OPENAI_API_KEY`, `GOOGLE_API_KEY`, or `NOUS_API_KEY`. Do not commit `.env`.

## Run locally

```bash
docker compose up -d --build
docker compose logs -f hermes-agent
```

To run a one-off CLI command, override the default gateway command:

```bash
docker compose run --rm hermes-agent --version
docker compose run --rm -it hermes-agent --tui
```

Hermes state, configuration, sessions, skills, and memory persist in the `hermes-data` volume mounted at `/opt/data`.

## Deploy to Kubernetes

The Kubernetes Deployment uses the upstream `nousresearch/hermes-agent:v0.23.3` image directly, pinned by manifest digest, so no image build or push is needed. Node affinity restricts the pod to `mooncake`, the node with the most available resources (16 CPU / ~29 GiB RAM vs ~14 GiB on `iseeyou`), and the PVC uses the `nfs-client` StorageClass (`ReadWriteMany`) so it can be rescheduled to another node if needed.

Create a secret containing provider and messaging credentials:

```bash
kubectl create namespace hermes
kubectl -n hermes create secret generic hermes-agent-secrets \
  --from-env-file=.env
kubectl apply -f k8s/pvc.yaml
kubectl apply -f k8s/deployment.yaml
kubectl -n hermes logs -f deployment/hermes-agent
```

Access the frontend with `kubectl apply -f k8s/service.yaml` (NodePort Service, same ports as the previous Helm install):

- Dashboard (web UI): `http://<node-ip>:30919` — sign in with the `HERMES_DASHBOARD_BASIC_AUTH_*` credentials from the Secret.
- API server: `http://<node-ip>:30642` — bearer auth via `API_SERVER_KEY` from the Secret.

No Ingress is configured: NodePort over the cluster network is sufficient, and both endpoints are auth-gated. If you need a hostname/TLS, add an Ingress in front of the `hermes-agent` Service (dashboard `9119`, api `8642`) behind your ingress controller. Polling gateways such as Telegram and Discord require outbound access only.

## Change the default model

Hermes model selection is stored in `/opt/data/config.yaml`, not in `LLM_MODEL`. Configure it interactively once:

```bash
docker compose run --rm -it hermes-agent model
```

For an unattended Kubernetes setup, persist a prepared `config.yaml` in the `/opt/data` volume before starting the Deployment.

## Security

- Keep `GATEWAY_ALLOW_ALL_USERS=false` unless open access is deliberate.
- Store API and bot tokens in a Kubernetes Secret, never in the image.
- Back up the `hermes-data` PVC; it contains agent state and credentials.
- Avoid exposing the dashboard or API server without authentication.
