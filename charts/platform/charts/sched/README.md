# sched

Seqera Intelligent Compute scheduler (sched), which places Nextflow tasks on cloud VMs it manages

![Version: 1.0.0](https://img.shields.io/badge/Version-1.0.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: v0.138.0](https://img.shields.io/badge/AppVersion-v0.138.0-informational?style=flat-square)

sched is the scheduler behind Seqera Intelligent Compute: it places the Nextflow tasks of Intelligent Compute runs on cloud VMs it creates and manages in your cloud account. It is usually deployed through the parent `platform` chart by setting `sched.enabled: true`, which also configures Platform to use it.

> [!WARNING]
> Preview: Seqera doesn't publish the sched image for self-hosted installs yet, and this chart's values may still change in a minor release.

Some basic familiarity with Helm is assumed. If you are new to Helm, please refer to the [Helm documentation](https://helm.sh/docs/).
We recommend reading through the `values.yaml` file to understand the configuration options available for the chart. Each entry is documented with `# --` comments describing its purpose and usage. Other annotations are used to automatically generate the README files and can be ignored:
- `# @section` — groups related values under a heading in the generated README
- `# @default` — documents a default value that is computed in the templates rather than set literally in `values.yaml`

## Requirements and configuration

Note that the Seqera charts do not automatically set `cr.seqera.io` as the registry where to pull images from, as we want to encourage users to use their own registries to improve reliability: instructions are available to [vendor the Seqera container images to your private registry](https://docs.seqera.io/platform-enterprise/enterprise/configuration/mirroring). We also recommend [vendoring the Seqera charts](https://github.com/seqeralabs/helm-charts/blob/master/VENDORING.md).

The required values to set in order to have a working installation are:
- The `.image` section pointing to your container registry.
- A PostgreSQL database under `.database`: `.database.host`, `.database.name`, `.database.username`, and the password at `.database.password` (or reference an existing Secret with `.database.existingSecretName`). sched creates its tables in the schema set at `.database.schema` (default `sched`) when it starts, so the database user needs the `CREATE` privilege on the database.
- A Redis instance under `.redis`. sched keeps its work queues and locks there, so don't share a Redis database index with another service.
- The domain sched listens on, set at `.global.schedDomain`. Platform, the task VMs and the Nextflow head job in your cloud account all call sched at `https://<schedDomain>`, so expose it through an Ingress (`.ingress.enabled`) that all of them can reach.
- The Seqera Platform Service connection details under `.global.platformServiceAddress` and `.global.platformServicePort`, used to fetch the keys Platform signs its tokens with, and the domain where Seqera Platform is accessible at `.global.platformExternalDomain`: sched accepts tokens issued by `https://<platformExternalDomain>/api` (override with `.platform.url`). When deploying this subchart as part of the parent `platform` umbrella chart, these values are inherited automatically from the parent chart's `global` section.
- The bucket or container sched keeps its availability history in, at `.lake.dataPath` (`s3://`, `az://` or `gs://`), with `.lake.region` for S3 or `.lake.azureAccountName` for Azure. sched's service account needs read, write, list and delete access to it. Set `.lake.enabled: false` for an install without one. On Azure, Workload Identity also needs the pod label `azure.workload.identity/use: "true"`, which you can set in `.podLabels`.
- Container registry credentials under the `.global.imageCredentials` section (can be the credentials for `cr.seqera.io` or your private registry where you vendored the images to).
  Alternatively, to avoid storing sensitive credentials in the values file, you can create a Kubernetes Secret containing the credentials and reference it in the `.global.imageCredentialsSecrets` value. Refer to [the Kubernetes docs](https://kubernetes.io/docs/tasks/configure-pod-container/pull-image-private-registry/#create-a-secret-by-providing-credentials-on-the-command-line) to create a Kubernetes Secret to store image pull credentials.
  * These credentials will be used by all the subcharts unless overridden in the specific subchart.
  * Multiple credentials can be specified to cover different registries or repositories within the same registry, e.g. you can set credentials for `cr.seqera.io/enterprise` (where Platform images are located) and `cr.seqera.io/ai` (where Seqera AI products are located).
  * Additional pull secrets can be defined in each `.image` section to extend the global credentials, if that image is located in a different registry.
  * Image pull secrets defined in the specific `.image` section will be added to the global ones, they won't replace them.
- Size sched for your workload: `resources` defaults to what Seqera runs sched with (200m CPU and 1.5 GiB requested, a 2 GiB memory limit); more details [here](https://github.com/seqeralabs/helm-charts/blob/master/charts/platform/docs/resources.md).

The Helm chart comes with several requirement checks that will validate the provided configuration before proceeding with the installation.

The pods meet the `restricted` Pod Security Standard. On OpenShift, `global.compatibility.openshift.adaptSecurityContext: auto` leaves their user and group to the `restricted-v2` SCC. A NetworkPolicy admits anyone to sched's API and only `networkPolicy.managementFrom` to its management port, whose endpoints answer without authentication; add Prometheus there when you scrape sched's metrics.

By default the chart selects the application images defined in the `appVersion` field of the `Chart.yaml` file, currently set as `v0.138.0`.

When a sensitive value is required (e.g. the database password, the Seqera license key), you can either provide it directly in the values file or reference an existing Kubernetes Secret containing the value. The key names to use in the provided Secret are specified in the values file comments.
Sensitive values provided as plain text by the user are always stored in a Kubernetes Secret created by the chart. When an external Secret is used instead, the chart instructs the components to read the sensitive value from the external Secret directly, without further storing copies of the sensitive value in the chart-created Secret.
Refer to [this example](https://github.com/seqeralabs/helm-charts/tree/master/charts/platform/examples/passwords-from-secrets) for a demonstration of how to create a Kubernetes Secret to store sensitive values.

## Installing the chart

To install the chart:

1. Download the default values file:
   ```console
   helm show values oci://public.cr.seqera.io/charts/sched --version 1.0.0 > values.yaml
   ```
2. Edit `values.yaml` to match your environment. We recommend removing entries whose defaults you don't need to override — this keeps your configuration file focused and easier to maintain across upgrades.
3. Install the chart with the release name `my-release`:
   ```console
   helm install my-release oci://public.cr.seqera.io/charts/sched \
     --version 1.0.0 \
     --namespace my-namespace \
     --create-namespace \
     -f values.yaml
   ```

For a list of available chart versions, see the chart repository: https://public.cr.seqera.io/repo/charts/sched

### Alternative: installing from the Helm repository

Charts are also published to a traditional Helm repository. This can be useful in environments where pulling from OCI registries is restricted:

```console
helm repo add seqeralabs https://seqeralabs.github.io/helm-charts
helm repo update
helm install my-release seqeralabs/sched \
  --version 1.0.0 \
  --namespace my-namespace \
  --create-namespace \
  -f values.yaml
```

## Upgrading the chart

When upgrading between versions, please refer to the [CHANGELOG.md](CHANGELOG.md) for breaking changes and migration instructions.

## Requirements

| Repository | Name | Version |
|------------|------|---------|
| file://../../../seqera-common | seqera-common | 3.x.x |
| oci://registry-1.docker.io/bitnamicharts | common | 2.x.x |

## Values

### Global: Images

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| global.imageRegistry | string | `""` | Container image registry applied to Platform and all subcharts. When set, this overrides component-level `image.registry` values |

### Global

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| global.platformExternalDomain | string | `"example.com"` | Domain where Seqera Platform listens |
| global.schedDomain | string | `"{{ printf \"sched.%s\" .Values.global.platformExternalDomain }}"` | Domain where sched listens. Platform, task VMs and the Nextflow head job in your cloud account call sched at `https://<schedDomain>`, so it must resolve and be reachable from all of them. Evaluated as a template |
| global.platformServiceAddress | string | `""` | Seqera Platform Service address, used to fetch Platform's token signing keys inside the cluster. Evaluated as a template |
| global.platformServicePort | int | `nil` | Seqera Platform Service port |
| global.compatibility.openshift.adaptSecurityContext | string | `"auto"` | Drop `runAsUser`, `runAsGroup` and `fsGroup` from the security contexts, so OpenShift's `restricted-v2` SCC can assign its own: `auto` on OpenShift only, `force` always, `disabled` never |

### Global: Ingress

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| global.ingress.enabled | bool | `false` | Enable Ingress for this chart. OR'd with the chart's local `ingress.enabled` so setting this once at the parent enables all subchart Ingresses. |
| global.ingress.path | string | `"/"` | Default path applied to ingress rules when `ingress.path` is not set. AWS ALB users should override to `/*`. |
| global.ingress.defaultPathType | string | `"Prefix"` | Default path type applied to ingress rules when `ingress.defaultPathType` is not set. `Prefix` works for nginx, traefik, AWS ALB, and most modern controllers. |
| global.ingress.ingressClassName | string | `""` | Default ingress class name applied when `ingress.ingressClassName` is not set |
| global.ingress.annotations | object | `{}` | Annotations merged into the Ingress. Local `ingress.annotations` wins on key collision. Evaluated as a template |
| global.ingress.extraLabels | object | `{}` | Extra labels merged into the Ingress. Local `ingress.extraLabels` wins on key collision. Evaluated as a template |
| global.ingress.tls | list | `[]` | TLS entries concatenated with the local `ingress.tls`. Evaluated as a template |

### Global: Image Credentials

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| global.imageCredentials | list | `[]` | Optional credentials to log in and fetch images from a private registry. These credentials are shared with all the subcharts automatically |
| global.imageCredentialsSecrets | list | `[]` | Optional list of existing Secrets containing image pull credentials to use for pulling images from private registries. These Secrets are shared with all the subcharts automatically |

### Application

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| micronautEnvironments | list | `[]` | Extra Micronaut environments to enable. The chart always adds `auth`, `k8s`, `redis` and `self-hosted` |
| cloudinfoEndpoint | string | `""` | URL of the CloudInfo service, which sched reads cloud instance types and prices from. When empty, sched uses `https://cloudinfo.seqera.io`. Evaluated as a template |
| vmAgentCdnBaseUrl | string | `""` | Base URL task VMs download the sched VM agent from. When empty, they download it from `https://fusionfs.seqera.io`. Evaluated as a template |
| management.port | int | `7071` | Port of sched's management endpoints: health checks, metrics and endpoints that describe its internals, all served without authentication. Neither sched's Service nor the Ingress routes it, so they can't be reached from outside the cluster: the probes call the pod on it directly, and only the metrics Service of `metrics.serviceMonitor` exposes it. Inside the cluster, `networkPolicy` limits who can reach it |

### Platform

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| platform.url | string | `"{{ printf \"https://%s\" (tpl .Values.global.platformExternalDomain .) }}"` | Platform's public URL, without a trailing slash. sched accepts Platform tokens issued by `<url>/api`. Evaluated as a template |
| platform.jwksUrl | string | `"{{ printf \"http://%s:%s/.well-known/jwks.json\" (tpl .Values.global.platformServiceAddress .) (toString .Values.global.platformServicePort) }}"` | URL of the key set Platform signs its tokens with. sched accepts a Platform token only if it verifies against this key set. The default reaches Platform's backend inside the cluster rather than `<url>/api/.well-known/jwks.json` through the Ingress. Evaluated as a template |
| platform.allowPrivateUrl | bool | `false` | Accept a Platform URL that resolves to a private, loopback or link-local address when sched checks a Platform personal access token. Turn on when Platform's domain resolves to a private address and personal access tokens are used against sched. Pipeline runs launched from Platform don't need it |

### Session

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| jwt.secret | string | `""` | Key sched signs its own tokens with: the VM agent, tunnel and VM bootstrap tokens, and UI session cookies. At least 32 characters. If neither this nor `existingSecretName` is set, a random 64-character value is generated on install and kept on upgrade. Changing it disconnects every running VM, which shuts down after 15 minutes. WARNING: Always explicitly set this value or use an existing secret when the chart is rendered without access to the cluster: Kustomize, Argo CD or `helm template`. Helm then cannot query the cluster to check if a secret already exists, causing it to regenerate a new random value on each render |
| jwt.existingSecretName | string | `""` | Name of an existing Secret containing the session key, as an alternative to the secret field. Note: the Secret must already exist in the same namespace at the time of deployment |
| jwt.existingSecretKey | string | `"SCHED_SECURITY_JWT_SECRET"` | Key in the existing Secret containing the session key |

### Lake

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| lake.enabled | bool | `true` | Keep sched's availability history and per-task CPU and memory samples in a bucket or container: the history feeds Intelligent Compute's spot availability estimates. Set to `false` for an install with no bucket or container |
| lake.dataPath | string | `""` | Bucket or container the lake writes to, such as `s3://my-bucket/`, `az://my-container/` or `gs://my-bucket/` (Google Cloud Storage is a preview). Required when `lake.enabled`. sched's pod identity needs to read, write, list and delete in it: see `serviceAccount.annotations`. Evaluated as a template |
| lake.region | string | `""` | Region of an `s3://` bucket. Required for `s3://` |
| lake.azureAccountName | string | `""` | Storage account of an `az://` container. Required for `az://` |

### Metrics

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| metrics.enabled | bool | `false` | Serve sched's metrics at `/prometheus` and `/metrics` on `management.port`. Scrape them from the pod, or with `metrics.serviceMonitor.enabled`: the Ingress never routes that port |
| metrics.serviceMonitor.enabled | bool | `false` | Create a Prometheus Operator ServiceMonitor that scrapes `/prometheus`, and a headless Service that exposes only `management.port` for it. Requires `metrics.enabled` and the ServiceMonitor CRD. With `networkPolicy.enabled`, also admit Prometheus in `networkPolicy.managementFrom` |
| metrics.serviceMonitor.namespace | string | `""` | Namespace of the ServiceMonitor. When empty, the release namespace |
| metrics.serviceMonitor.interval | string | `""` | Scrape interval, such as `30s`. When empty, Prometheus's default |
| metrics.serviceMonitor.scrapeTimeout | string | `""` | Scrape timeout, such as `10s`. When empty, Prometheus's default |
| metrics.serviceMonitor.labels | object | `{}` | Extra labels for the ServiceMonitor, such as the one your Prometheus selects them by |

### Database

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| database.host | string | `""` | PostgreSQL database hostname |
| database.port | int | `5432` | PostgreSQL database port |
| database.name | string | `""` | PostgreSQL database name |
| database.schema | string | `"sched"` | PostgreSQL schema sched creates its tables in |
| database.username | string | `""` | PostgreSQL database username |
| database.password | string | `""` | PostgreSQL database password |
| database.existingSecretName | string | `""` | Name of an existing Secret containing credentials for the PostgreSQL database, as an alternative to the password field. Note: the Secret must already exist in the  same namespace at the time of deployment |
| database.existingSecretKey | string | `"SCHED_DB_PASSWORD"` | Key in the existing Secret containing the password for the PostgreSQL database |
| database.enableTls | bool | `false` | Require TLS for the PostgreSQL database connection |

### Redis

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| redis.host | string | `""` | Redis hostname |
| redis.port | int | `6379` | Redis port |
| redis.database | int | `0` | Redis database index |
| redis.enableTls | bool | `false` | Enable TLS when connecting to Redis |
| redis.password | string | `""` | Redis password |
| redis.existingSecretName | string | `""` | Name of an existing Secret containing the Redis password, as an alternative to the password field. Note: the Secret must already exist in the same namespace at the time of deployment |
| redis.existingSecretKey | string | `"REDIS_PASSWORD"` | Key in the existing Secret containing the Redis password |

### Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| image.registry | string | `""` | Container image registry |
| image.repository | string | `"enterprise/sched/server"` | Container image repository |
| image.tag | string | `"{{ .chart.AppVersion }}"` | Container image tag. Defaults to the chart's appVersion (the `appVersion` field in Chart.yaml) |
| image.digest | string | `""` | Container image digest in the format `sha256:1234abcdef` |
| image.pullPolicy | string | `"IfNotPresent"` | imagePullPolicy for the container Ref: https://kubernetes.io/docs/concepts/containers/images/#pre-pulled-images |
| image.pullSecrets | list | `[]` | List of imagePullSecrets Secrets must be created in the same namespace, for example using the .extraDeploy array Ref: https://kubernetes.io/docs/tasks/configure-pod-container/pull-image-private-registry/ |

### Service

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| service | object | `{"extraOptions":{},"extraServices":[],"http":{"name":"http","nodePort":null,"port":80,"targetPort":7070},"type":"ClusterIP"}` | Service configuration |
| service.type | string | `"ClusterIP"` | Service type. Note: ingresses using AWS ALB require the service to be NodePort |
| service.http.name | string | `"http"` | Service name to use |
| service.http.port | int | `80` | Service port |
| service.http.targetPort | int | `7070` | Port on the pod/container that the Service forwards traffic to, distinct from the Service's external port. sched listens on it, so it must be a number |
| service.http.nodePort | string | `nil` | Service node port, only used when service.type is Nodeport or LoadBalancer Choose port between 30000-32767, unless the cluster was configured differently than default |
| service.extraServices | list | `[]` | Other services that should live in the Service object https://kubernetes.io/docs/concepts/services-networking/service/#defining-a-service |
| service.extraOptions | object | `{}` | Extra Service options to place under .spec (for example, clusterIP, loadBalancerIP, externalTrafficPolicy, externalIPs). Evaluated as a template |

### Network Policy

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| networkPolicy.enabled | bool | `true` | Create a NetworkPolicy that admits traffic to sched's API (`service.http.targetPort` and the `service.extraServices` ports) from anywhere, and to `management.port` only from `networkPolicy.managementFrom`. The kubelet's probes come from the node, which a NetworkPolicy doesn't block. Takes effect only with a network plugin that enforces NetworkPolicy |
| networkPolicy.managementFrom | list | `[]` | Peers admitted to `management.port`, as NetworkPolicy `from` entries, such as the namespace Prometheus runs in. Evaluated as a template |
| networkPolicy.extraIngress | list | `[]` | Extra NetworkPolicy ingress rules. Evaluated as a template |

### Deployment

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| initContainers | list | `[]` | Additional init containers for the pod. Evaluated as a template |
| command | list | `[]` | Override default container command (useful when using custom images) |
| args | list | `[]` | Override default container args (useful when using custom images) |
| podLabels | object | `{}` | Additional labels for the pod. Evaluated as a template |
| podAnnotations | object | `{}` | Additional annotations for the pod. Evaluated as a template |
| extraOptionsSpec | object | `{"replicas":2}` | Extra options to place under .spec (e.g. replicas, strategy, revisionHistoryLimit, etc). Evaluated as a template |
| extraOptionsTemplateSpec | object | `{}` | Extra options to place under .spec.template.spec (e.g. nodeSelector, affinity, restartPolicy, etc). Evaluated as a template |
| podAntiAffinityPreset | string | `"soft"` | Spread sched's pods across nodes, so losing a node doesn't take every replica: `soft` prefers different nodes, `hard` requires them, and an empty value turns it off. Ignored when `extraOptionsTemplateSpec.affinity` is set |
| terminationGracePeriodSeconds | int | `65` | Seconds Kubernetes waits for a pod to stop before killing it. Covers the preStop wait plus sched's 35-second graceful shutdown |
| lifecycleHooks | object | `{"preStop":{"exec":{"command":["sleep","15"]}}}` | Lifecycle hooks for the sched container. The preStop wait lets the load balancer stop sending requests before sched shuts down |
| pdb.create | bool | `true` | Create a PodDisruptionBudget for sched |
| pdb.maxUnavailable | int | `1` | Maximum number of sched pods that can be unavailable during a voluntary disruption |

### Deployment: Environment

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| extraEnvVars | list | `[]` | Extra environment variables |
| extraEnvVarsCMs | list | `[]` | List of ConfigMaps containing extra env vars |
| extraEnvVarsSecrets | list | `[]` | List of Secrets containing extra env vars |

### Deployment: Volumes

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| extraVolumes | list | `[]` | List of volumes to add to the deployment (evaluated as template). Requires setting `extraVolumeMounts` |
| extraVolumeMounts | list | `[]` | List of volume mounts to add to the container (evaluated as template). Normally used with `extraVolumes` |

### Security Context

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| podSecurityContext.enabled | bool | `true` | Enable pod Security Context |
| podSecurityContext.fsGroup | int | `101` | Sets the GID that Kubernetes will apply to mounted volumes and created files so processes in the pod can share group-owned access |
| containerSecurityContext.enabled | bool | `true` | Enable container Security Context |
| containerSecurityContext.runAsUser | int | `101` | UID the container processes run as (overrides container image default) |
| containerSecurityContext.runAsGroup | int | `101` | GID the container processes run as |
| containerSecurityContext.runAsNonRoot | bool | `true` | Boolean that requires the container to run as a non-root UID (prevents starting if UID 0) |
| containerSecurityContext.privileged | bool | `false` | Run the container unprivileged |
| containerSecurityContext.allowPrivilegeEscalation | bool | `false` | Stop processes from gaining more privileges than their parent |
| containerSecurityContext.readOnlyRootFilesystem | bool | `true` | Mounts the container root filesystem read-only to prevent in-place writes or tampering |
| containerSecurityContext.capabilities | object | `{"drop":["ALL"]}` | Fine-grained Linux kernel privileges to add or drop for the container |
| containerSecurityContext.seccompProfile | object | `{"type":"RuntimeDefault"}` | Seccomp profile of the container. `RuntimeDefault`, with the settings above, meets the `restricted` Pod Security Standard |

### Resources

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| resources | object | `{"limits":{"memory":"2Gi"},"requests":{"cpu":"200m","memory":"1536Mi"}}` | Container requests and limits. The defaults are what Seqera runs sched with: its memory settles at about 1.5 GiB and peaks below 2 GiB |

### Init Container Dependencies

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| initContainerDependencies.enabled | bool | `true` | Enable init containers that coordinate startup dependencies |

### Init Container Dependencies: Wait for Redis

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| initContainerDependencies.waitForRedis.enabled | bool | `true` | Enable wait for Redis init container before starting the main container |
| initContainerDependencies.waitForRedis.image.registry | string | `""` | Override default wait for Redis init container image |
| initContainerDependencies.waitForRedis.image.repository | string | `"redis"` | Init container image repository |
| initContainerDependencies.waitForRedis.image.tag | string | `"7-alpine"` | Init container image tag |
| initContainerDependencies.waitForRedis.image.digest | string | `""` | Init container image digest in the format `sha256:1234abcdef` |
| initContainerDependencies.waitForRedis.image.pullPolicy | string | `"IfNotPresent"` | imagePullPolicy for the init container |
| initContainerDependencies.waitForRedis.securityContext.runAsUser | int | `101` | UID the container processes run as (overrides container image default) |
| initContainerDependencies.waitForRedis.securityContext.runAsGroup | int | `101` | GID the container processes run as |
| initContainerDependencies.waitForRedis.securityContext.runAsNonRoot | bool | `true` | Require the container to run as a non-root UID (prevents starting if UID is 0) |
| initContainerDependencies.waitForRedis.securityContext.privileged | bool | `false` | Run the container unprivileged |
| initContainerDependencies.waitForRedis.securityContext.allowPrivilegeEscalation | bool | `false` | Stop processes from gaining more privileges than their parent |
| initContainerDependencies.waitForRedis.securityContext.readOnlyRootFilesystem | bool | `true` | Mount the container root filesystem read-only to prevent in-place writes or tampering |
| initContainerDependencies.waitForRedis.securityContext.capabilities | object | `{"drop":["ALL"]}` | Fine-grained Linux kernel privileges to add or drop for the container |
| initContainerDependencies.waitForRedis.securityContext.seccompProfile | object | `{"type":"RuntimeDefault"}` | Seccomp profile of the container |
| initContainerDependencies.waitForRedis.resources | object | `{"limits":{"memory":"100Mi"},"requests":{"cpu":"0.5","memory":"50Mi"}}` | Container requests and limits for different resources like CPU or memory |
| initContainerDependencies.waitForRedis.extraEnvVars | list | `[]` | Additional environment variables for the init container |
| initContainerDependencies.waitForRedis.extraVolumeMounts | list | `[]` | Additional volume mounts for the init container (e.g. to mount a CA certificate) |

### Init Container Dependencies: Wait for PostgreSQL

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| initContainerDependencies.waitForPostgres.enabled | bool | `true` | Enable wait for PostgreSQL init container before starting the main container |
| initContainerDependencies.waitForPostgres.image.registry | string | `""` | Override default wait for PostgreSQL init container image |
| initContainerDependencies.waitForPostgres.image.repository | string | `"postgres"` | Init container image repository |
| initContainerDependencies.waitForPostgres.image.tag | string | `"16-alpine"` | Init container image tag |
| initContainerDependencies.waitForPostgres.image.digest | string | `""` | Init container image digest in the format `sha256:1234abcdef` |
| initContainerDependencies.waitForPostgres.image.pullPolicy | string | `"IfNotPresent"` | imagePullPolicy for the init container |
| initContainerDependencies.waitForPostgres.securityContext.runAsUser | int | `101` | UID the container processes run as (overrides container image default) |
| initContainerDependencies.waitForPostgres.securityContext.runAsGroup | int | `101` | GID the container processes run as |
| initContainerDependencies.waitForPostgres.securityContext.runAsNonRoot | bool | `true` | Require the container to run as a non-root UID (prevents starting if UID is 0) |
| initContainerDependencies.waitForPostgres.securityContext.privileged | bool | `false` | Run the container unprivileged |
| initContainerDependencies.waitForPostgres.securityContext.allowPrivilegeEscalation | bool | `false` | Stop processes from gaining more privileges than their parent |
| initContainerDependencies.waitForPostgres.securityContext.readOnlyRootFilesystem | bool | `true` | Mount the container root filesystem read-only to prevent in-place writes or tampering |
| initContainerDependencies.waitForPostgres.securityContext.capabilities | object | `{"drop":["ALL"]}` | Fine-grained Linux kernel privileges to add or drop for the container |
| initContainerDependencies.waitForPostgres.securityContext.seccompProfile | object | `{"type":"RuntimeDefault"}` | Seccomp profile of the container |
| initContainerDependencies.waitForPostgres.resources | object | `{"limits":{"memory":"100Mi"},"requests":{"cpu":"0.5","memory":"50Mi"}}` | Container requests and limits for different resources like CPU or memory |
| initContainerDependencies.waitForPostgres.extraEnvVars | list | `[]` | Additional environment variables for the init container. `PSQL_EXTRA_ARGS` is appended verbatim to the `psql` readiness check command |
| initContainerDependencies.waitForPostgres.extraVolumeMounts | list | `[]` | Additional volume mounts for the init container (e.g. to mount a CA certificate) |

### Probes: Startup

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| startupProbe.enabled | bool | `true` | Enable startup probe |
| startupProbe.httpGet.path | string | `"/health/liveness"` | HTTP GET path for startup probe |
| startupProbe.httpGet.port | string | `"{{ .Values.management.port }}"` | HTTP GET port for startup probe. Evaluated as a template |
| startupProbe.periodSeconds | int | `5` | Often set longer to avoid frequent checks while starting |
| startupProbe.timeoutSeconds | int | `5` | Can be longer to allow slow initialization responses |
| startupProbe.failureThreshold | int | `36` | Consecutive failures during startup before killing the container (instead of immediate restarts) |
| startupProbe.successThreshold | int | `1` | Number of consecutive successes required to consider startup complete and enable liveness/readiness |

### Probes: Readiness

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| readinessProbe.enabled | bool | `true` | Enable readiness probe |
| readinessProbe.httpGet.path | string | `"/health/readiness"` | HTTP GET path for readiness probe |
| readinessProbe.httpGet.port | string | `"{{ .Values.management.port }}"` | HTTP GET port for readiness probe. Evaluated as a template |
| readinessProbe.periodSeconds | int | `5` | Regular check interval during normal operation |
| readinessProbe.timeoutSeconds | int | `5` | Short timeout to detect unresponsive containers for readiness |
| readinessProbe.failureThreshold | int | `3` | Consecutive failures before marking the container Unready (no restart) |
| readinessProbe.successThreshold | int | `1` | Number of consecutive successes required to mark the container Ready after failures |

### Probes: Liveness

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| livenessProbe.enabled | bool | `true` | Enable liveness probe |
| livenessProbe.httpGet.path | string | `"/health/liveness"` | HTTP GET path for liveness probe |
| livenessProbe.httpGet.port | string | `"{{ .Values.management.port }}"` | HTTP GET port for liveness probe. Evaluated as a template |
| livenessProbe.periodSeconds | int | `10` | Regular check interval during normal operation |
| livenessProbe.timeoutSeconds | int | `5` | Short timeout to detect hung containers quickly |
| livenessProbe.failureThreshold | int | `3` | Consecutive failures before restarting the container |
| livenessProbe.successThreshold | int | `1` | Typically 1 (usually ignored) |

### Service Account

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| serviceAccount | object | `{"annotations":{},"automountServiceAccountToken":false,"create":true,"imagePullSecretNames":[],"name":""}` | Service account configuration |
| serviceAccount.create | bool | `true` | Whether to create a ServiceAccount. When `true`, the ServiceAccount named by `serviceAccount.name` is created (a `<release>-<chart>-sa` name is generated when it is unset). Set to `false` to use an existing, externally-managed ServiceAccount referenced by `serviceAccount.name`. |
| serviceAccount.name | string | `""` | Name of the ServiceAccount used by this chart's workloads. When empty, a name is generated from the release name. Applies whether the ServiceAccount is created by this chart (`create: true`) or managed externally (`create: false`). |
| serviceAccount.annotations | object | `{}` | Service account annotations |
| serviceAccount.imagePullSecretNames | list | `[]` | Names of Secrets containing credentials to pull images from registries |
| serviceAccount.automountServiceAccountToken | bool | `false` | Mount the ServiceAccount token in sched's pods. sched never calls the Kubernetes API, and the lake's pod identity (IRSA, EKS Pod Identity, GKE or Azure Workload Identity) doesn't need it |

### Ingress

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| ingress.enabled | bool | `false` | Enable ingress for sched |
| ingress.path | string | `""` | Path for the main ingress rule. When empty, falls back to `global.ingress.path` |
| ingress.defaultPathType | string | `""` | Default path type for the Ingress. When empty, falls back to `global.ingress.defaultPathType` |
| ingress.defaultBackend | object | `{}` | Configure the default service for the ingress (evaluated as template) Important: make sure only one defaultBackend is defined across the k8s cluster: if the ingress doesn't reconcile successfully, 'describe ingress <name>' will report problems |
| ingress.extraHosts | list | `[]` | Additional hosts you want to include. Evaluated as a template. Each path's backend takes either `portNumber` or `portName` (e.g. `use-annotation` to reference an ALB action defined via `ingress.annotations`). |
| ingress.annotations | object | `{}` | Ingress annotations specific to your load balancer. Evaluated as a template |
| ingress.extraLabels | object | `{}` | Additional labels for the ingress object. Evaluated as a template |
| ingress.ingressClassName | string | `""` | Name of the ingress class (replaces the deprecated annotation `kubernetes.io/ingress.class`). When empty, falls back to `global.ingress.ingressClassName` |
| ingress.tls | list | `[]` | TLS configuration. Evaluated as a template |

### Extra Deploy

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| extraDeploy | list | `[]` | Array of extra objects to deploy with the release |

### Common Metadata

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| commonAnnotations | object | `{}` | Annotations to add to all deployed objects |
| commonLabels | object | `{}` | Labels to add to all deployed objects |
| secretLabels | object | `{}` | Additional labels for the Secret objects. Evaluated as a template |
| secretAnnotations | object | `{}` | Additional annotations for the Secret objects. Evaluated as a template |
| configMapLabels | object | `{}` | Additional labels for the ConfigMap objects. Evaluated as a template |
| configMapAnnotations | object | `{}` | Additional annotations for the ConfigMap objects. Evaluated as a template |

## Licensing

Seqera® and Nextflow® are registered trademarks of Seqera Labs.

Licensed under the Apache License, Version 2.0 (the "License"); you may not use this file except in compliance with the License. You may obtain a copy of the License at

http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the specific language governing permissions and limitations under the License.
