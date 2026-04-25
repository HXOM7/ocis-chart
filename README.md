# oCIS Helm Chart — Community Edition
[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/ocis-community)](https://artifacthub.io/packages/search?repo=ocis-community)


Unofficial community Helm chart for deploying [oCIS (ownCloud Infinite Scale)](https://owncloud.dev) on Kubernetes.

Built around the **KISS principle**: one container, one PVC, zero dependencies.

> **Disclaimer** — This is a community project, not affiliated with ownCloud GmbH.

## Prerequisites

- Kubernetes 1.19+
- Helm 3.8+
- A `ReadWriteOnce` StorageClass (or an existing PVC)

## Installation

```bash
helm repo add ocis-community https://HXOM7.github.io/ocis-chart
helm repo update

helm install ocis ocis-community/ocis \
  --namespace ocis --create-namespace \
  --set ocis.url=https://cloud.example.com \
  --set ingress.enabled=true \
  --set ingress.className=nginx \
  --set "ingress.hosts[0].host=cloud.example.com" \
  --set "ingress.hosts[0].paths[0].path=/" \
  --set "ingress.hosts[0].paths[0].pathType=Prefix"
```

### Local / dev (Kind, Minikube)

```bash
helm install ocis . \
  --namespace ocis --create-namespace \
  --set ocis.url=https://localhost:9200 \
  --set ocis.demoUsers=true \
  --set ingress.enabled=false

kubectl port-forward -n ocis svc/ocis 9200:9200
# Open https://localhost:9200 (accept the self-signed cert warning)
```

## Configuration

### Core

| Parameter | Description | Default |
|-----------|-------------|---------|
| `replicaCount` | Always `1` — single-process mode | `1` |
| `image.repository` | Docker image | `owncloud/ocis` |
| `image.tag` | Image tag (defaults to `appVersion`) | `""` |
| `image.pullPolicy` | Pull policy | `IfNotPresent` |
| `imagePullSecrets` | Secrets for private registries | `[]` |
| `nameOverride` | Override the chart name portion | `""` |
| `fullnameOverride` | Override the full release name | `""` |

### oCIS settings (`ocis.*`)

| Parameter | Description | Default |
|-----------|-------------|---------|
| `ocis.url` | External URL — **must start with `https://`** | `https://ocis.example.com` |
| `ocis.logLevel` | Log verbosity: `error` `warn` `info` `debug` | `info` |
| `ocis.insecure` | Accept self-signed certs for internal services | `true` |
| `ocis.adminPassword` | Admin password (creates a Secret) | `""` |
| `ocis.existingSecret` | Existing Secret with `admin-password` key | `""` |
| `ocis.demoUsers` | Create demo users on first boot (dev only) | `false` |
| `ocis.configDir` | Config directory inside the PVC | `/var/lib/ocis/config` |

### Proxy (`proxy.*`)

| Parameter | Description | Default |
|-----------|-------------|---------|
| `proxy.tls` | Let oCIS terminate TLS (keep `false` — use Ingress instead) | `false` |
| `proxy.httpAddr` | Main HTTP listen address | `0.0.0.0:9200` |
| `proxy.debugAddr` | Debug / health / metrics address | `0.0.0.0:9205` |

### Service

| Parameter | Description | Default |
|-----------|-------------|---------|
| `service.type` | Service type | `ClusterIP` |
| `service.port` | Service port for the main HTTP endpoint | `9200` |

### Ingress

| Parameter | Description | Default |
|-----------|-------------|---------|
| `ingress.enabled` | Create an Ingress resource | `false` |
| `ingress.className` | `ingressClassName` (e.g. `nginx`, `traefik`) | `""` |
| `ingress.annotations` | Ingress annotations | `{}` |
| `ingress.hosts` | Virtual hosts and paths | see `values.yaml` |
| `ingress.tls` | TLS blocks (secretName + hosts) | `[]` |

### Persistence

| Parameter | Description | Default |
|-----------|-------------|---------|
| `persistence.enabled` | Create a PVC | `true` |
| `persistence.storageClass` | StorageClass (`"-"` = static PV) | `""` |
| `persistence.accessModes` | Access modes | `[ReadWriteOnce]` |
| `persistence.size` | PVC size | `10Gi` |
| `persistence.existingClaim` | Use an existing PVC | `""` |

### Metrics / Prometheus

| Parameter | Description | Default |
|-----------|-------------|---------|
| `metrics.enabled` | Expose port 9205 on the Service | `false` |
| `metrics.serviceMonitor.enabled` | Create a Prometheus Operator `ServiceMonitor` | `false` |
| `metrics.serviceMonitor.namespace` | Namespace for the `ServiceMonitor` | release namespace |
| `metrics.serviceMonitor.interval` | Scrape interval | `30s` |
| `metrics.serviceMonitor.scrapeTimeout` | Scrape timeout | `10s` |
| `metrics.serviceMonitor.labels` | Extra labels on the `ServiceMonitor` | `{}` |

### Pod / scheduling

| Parameter | Description | Default |
|-----------|-------------|---------|
| `serviceAccount.create` | Create a `ServiceAccount` | `true` |
| `serviceAccount.annotations` | SA annotations (IRSA, Workload Identity…) | `{}` |
| `podAnnotations` | Extra pod annotations | `{}` |
| `podLabels` | Extra pod labels | `{}` |
| `podSecurityContext` | Pod-level security context | `runAsUser/Group: 1000, fsGroup: 1000` |
| `securityContext` | Container-level security context | `runAsNonRoot: true`, no privilege escalation |
| `resources` | CPU/memory requests and limits | `{}` |
| `nodeSelector` | Node selector | `{}` |
| `tolerations` | Tolerations | `[]` |
| `affinity` | Affinity rules | `{}` |
| `extraEnv` | Extra env vars injected into the container | `[]` |
| `extraVolumes` | Extra volumes | `[]` |
| `extraVolumeMounts` | Extra volume mounts | `[]` |

## Admin password

**Option A — Existing secret** (recommended for production):
```bash
kubectl create secret generic ocis-admin \
  --from-literal=admin-password=<strong-password> \
  -n ocis

helm install ocis . --set ocis.existingSecret=ocis-admin
```

**Option B — Chart-managed secret** (quick start):
```bash
helm install ocis . --set ocis.adminPassword=changeme
```
> The password ends up in `helm get values`. Prefer option A for production.

**Option C — Auto-generated** (default):  
Leave both empty. oCIS generates a password on first boot. Retrieve it with:
```bash
kubectl exec -n ocis deploy/ocis \
  -- cat /var/lib/ocis/config/ocis.yaml | grep -A1 "admin"
```

## S3 object storage

Switch user-file storage to any S3-compatible backend via `extraEnv`:

```yaml
extraEnv:
  - name: STORAGE_USERS_DRIVER
    value: "s3ng"
  - name: STORAGE_USERS_S3NG_ENDPOINT
    value: "https://s3.example.com"
  - name: STORAGE_USERS_S3NG_REGION
    value: "us-east-1"
  - name: STORAGE_USERS_S3NG_BUCKET
    value: "ocis"
  - name: STORAGE_USERS_S3NG_ACCESS_KEY
    valueFrom:
      secretKeyRef:
        name: my-s3-secret
        key: access-key
  - name: STORAGE_USERS_S3NG_SECRET_KEY
    valueFrom:
      secretKeyRef:
        name: my-s3-secret
        key: secret-key
```

See `values.yaml` for more `extraEnv` examples: LDAP, SMTP, OIDC, Collabora/WOPI, Redis/NATS.

## Running tests

```bash
helm test ocis -n ocis
```

The test pod performs an HTTP connectivity check against the main service port.

## Design decisions

| Decision | Reason |
|----------|--------|
| Single binary (`ocis server`) | oCIS ships as a self-contained monolith — no orchestration of microservices needed |
| `Recreate` strategy | PVC is `ReadWriteOnce`; rolling updates would block on attachment |
| `replicaCount: 1` | BoltDB (embedded) does not support concurrent writes |
| `Deployment` not `StatefulSet` | No stable network identity needed for a single replica |
| No sub-charts | Zero `helm dependency update`; works air-gapped |

## Contributing

Issues and PRs are welcome on [GitHub](https://github.com/HXOM7/ocis-chart).

## License

[Apache License 2.0](./LICENSE)
