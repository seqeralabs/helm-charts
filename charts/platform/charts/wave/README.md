# wave

On-demand containers provisioning service

![Version: 1.0.0](https://img.shields.io/badge/Version-1.0.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: v1.48.1](https://img.shields.io/badge/AppVersion-v1.48.1-informational?style=flat-square)

Some basic familiarity with Helm is assumed. If you are new to Helm, please refer to the [Helm documentation](https://helm.sh/docs/).
We recommend reading through the `values.yaml` file to understand the configuration options available for the chart. Each entry is documented with `# --` comments describing its purpose and usage. Other annotations are used to automatically generate the README files and can be ignored:
- `# @section` — groups related values under a heading in the generated README
- `# @default` — documents a default value that is computed in the templates rather than set literally in `values.yaml`

## Requirements and configuration

Note that the Seqera charts do not automatically set `cr.seqera.io` as the registry where to pull images from, as we want to encourage users to use their own registries to improve reliability: instructions are available to [vendor the Seqera container images to your private registry](https://docs.seqera.io/platform-enterprise/enterprise/configuration/mirroring). We also recommend [vendoring the Seqera charts](https://github.com/seqeralabs/helm-charts/blob/master/VENDORING.md).

The required values to set in order to have a working installation are:
- The `.image` section pointing to your container registry.
- The database connection details for the PostgreSQL database under the `.database` section.
- The redis connection details under the `.redis` section.
- Container registry credentials under the `.global.imageCredentials` section (can be the credentials for `cr.seqera.io` or your private registry where you vendored the images to).
  Alternatively, to avoid storing sensitive credentials in the values file, you can create a Kubernetes Secret containing the credentials and reference it in the `.global.imageCredentialsSecrets` value. Refer to [the Kubernetes docs](https://kubernetes.io/docs/tasks/configure-pod-container/pull-image-private-registry/#create-a-secret-by-providing-credentials-on-the-command-line) to create a Kubernetes Secret to store image pull credentials.
  * These credentials will be used by all the subcharts unless overridden in the specific subchart.
  * Multiple credentials can be specified to cover different registries or repositories within the same registry, e.g. you can set credentials for `cr.seqera.io/enterprise` (where Platform images are located) and `cr.seqera.io/ai` (where Seqera AI products are located).
  * Additional pull secrets can be defined in each `.image` section to extend the global credentials, if that image is located in a different registry.
  * Image pull secrets defined in the specific `.image` section will be added to the global ones, they won't replace them.
- Define appropriate resources for each component, look for `resources` sections in the `values.yaml` file, sane defaults are recommended in a comment; more details [here](https://github.com/seqeralabs/helm-charts/blob/master/charts/platform/docs/resources.md).

### Wave build features

By default the chart deploys Wave Lite. The full Wave experience (on-demand container builds, mirroring, scanning and blob cache) is enabled through the `build`, `mirror`, `scan` and `blobCache` values, and requires additional AWS infrastructure: an Amazon EKS cluster, an Amazon EFS file system, Amazon ECR repositories, an Amazon S3 bucket and a dedicated build node group. Follow the [Enable Wave builds](https://docs.seqera.io/wave/install/aws-build) guide in the Seqera documentation to prepare the infrastructure, or start from the [build installation example](https://github.com/seqeralabs/helm-charts/tree/master/charts/platform/charts/wave/examples/build), which has a Terraform file for it and the matching values.

When `build.enabled` is `true`, the chart creates, in addition to the Wave Deployment:
- a build namespace (`build.namespace`, `<release namespace>-build` by default) where build, scan and mirror pods run, with its own ServiceAccount (see the [ServiceAccounts documentation](https://github.com/seqeralabs/helm-charts/blob/master/charts/platform/docs/service-accounts.md)), and a `Role` and `RoleBinding` allowing Wave to manage pods and jobs there;
- the storage for the ReadWriteMany build workspace, mounted in Wave at `/efs/wave/build`: a `PersistentVolume` and `PersistentVolumeClaim` backed by Amazon EFS in both the Wave and the build namespaces (build pods stay `Pending` without the claim in the build namespace). The cluster-scoped names include the release namespace, so the same release name can be installed in several namespaces, each with its own EFS file system.

In build mode the Wave pod also needs an AWS identity (S3 access and ECR token exchange): annotate its ServiceAccount with an IRSA role through `serviceAccount.annotations`, or associate a role with it through EKS Pod Identity, see the [ServiceAccounts documentation](https://github.com/seqeralabs/helm-charts/blob/master/charts/platform/docs/service-accounts.md#aws-identity-of-the-wave-deployment-in-build-mode).

The chart does not create the AWS infrastructure: you must provide the EFS file system (`build.awsEfsId`, required) and its CSI driver, the repository for the built images (`build.repo`, required) and the S3 bucket (`build.s3.bucket`, required), plus the ECR repositories, S3 bucket, IAM permissions and build node group described in the guide. Enabling the build features also switches the Micronaut environments from `lite` to `k8s` and `rate-limit` (see `micronautEnvironments`), and Seqera recommends increasing the Wave `resources`: see the comment in `values.yaml`.

The Helm chart comes with several requirement checks that will validate the provided configuration before proceeding with the installation.

By default the chart selects the application images defined in the `appVersion` field of the `Chart.yaml` file, currently set as `v1.48.1`.

When a sensitive value is required (e.g. the database password, the Seqera license key), you can either provide it directly in the values file or reference an existing Kubernetes Secret containing the value. The key names to use in the provided Secret are specified in the values file comments.
Sensitive values provided as plain text by the user are always stored in a Kubernetes Secret created by the chart. When an external Secret is used instead, the chart instructs the components to read the sensitive value from the external Secret directly, without further storing copies of the sensitive value in the chart-created Secret.
Refer to [this example](https://github.com/seqeralabs/helm-charts/tree/master/charts/platform/examples/passwords-from-secrets) for a demonstration of how to create a Kubernetes Secret to store sensitive values.

## Installing the chart

To install the chart:

1. Download the default values file:
   ```console
   helm show values oci://public.cr.seqera.io/charts/wave --version 1.0.0 > values.yaml
   ```
2. Edit `values.yaml` to match your environment. We recommend removing entries whose defaults you don't need to override — this keeps your configuration file focused and easier to maintain across upgrades.
3. Install the chart with the release name `my-release`:
   ```console
   helm install my-release oci://public.cr.seqera.io/charts/wave \
     --version 1.0.0 \
     --namespace my-namespace \
     --create-namespace \
     -f values.yaml
   ```

For a list of available chart versions, see the chart repository: https://public.cr.seqera.io/repo/charts/wave

### Alternative: installing from the Helm repository

Charts are also published to a traditional Helm repository. This can be useful in environments where pulling from OCI registries is restricted:

```console
helm repo add seqeralabs https://seqeralabs.github.io/helm-charts
helm repo update
helm install my-release seqeralabs/wave \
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
| global.podLabels | object | `{}` | Labels merged into the pod template of every component in this chart (e.g. team, cost-center, or policy labels). A component's local `podLabels` and the chart's `commonLabels` win on key collision. Applied to pod templates only, not to the immutable Deployment/StatefulSet selector, so they can be changed without breaking upgrades. When deploying as part of the parent `platform` umbrella chart, this value is inherited from the parent chart's `global` section. Evaluated as a template |
| global.podAnnotations | object | `{}` | Annotations merged into the pod template of every component in this chart (e.g. observability or compliance annotations). A component's local `podAnnotations` and the chart's `commonAnnotations` win on key collision. When deploying as part of the parent `platform` umbrella chart, this value is inherited from the parent chart's `global` section. Evaluated as a template |
| global.platformExternalDomain | string | `"example.com"` | Domain where Seqera Platform listens |
| global.waveDomain | string | `"{{ printf \"wave.%s\" .Values.global.platformExternalDomain }}"` | Domain where Wave listens. Evaluated as a template |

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

### Build

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| build.enabled | bool | `false` | Enable build features in Wave |
| build.awsEfsId | string | `""` | AWS EFS id to use for the build workspace. The wave server pod stores build objects in the EFS mount, which is shared with wave build pods. Use a separate EFS file system for each installation |
| build.awsEfsAccessPointId | string | `""` | Id of an EFS access point (`fsap-...`) of `build.awsEfsId` to mount instead of the root of the file system. Recommended: the root of a new EFS file system is owned by root with mode 755, but Wave runs as UID 101 and can't write to it (builds fail with "Permission denied"). Create the access point with POSIX user `101:101` and a root directory (e.g. `/wave`) created with owner `101:101` and permissions `755`: EFS then makes every client of the volume, including the build pods, act as that user. Without an access point, change the permissions of the root of the file system yourself, for example with a one-off pod running as root. A PersistentVolume can't change its volume source: to add or change the access point of an existing installation, scale Wave down, delete the chart's PersistentVolumeClaims and PersistentVolumes (the data is kept, as their reclaim policy is `Retain`), then upgrade |
| build.repo | string | `""` | Default container repository where Wave pushes the images it builds, e.g. `<account>.dkr.ecr.<region>.amazonaws.com/wave/build`. Required when build is enabled. Requests that don't name their own repository use it, with or without Seqera Platform. The repository must already exist (Amazon ECR does not create it on push), and its registry needs credentials in `build.registries`. Requests can name another repository (`buildRepository`), whose credentials Wave only takes from the Platform access token of the request, unless the registry host is the same as the one of `build.repo` or `build.cache`: then Wave uses `build.registries` credentials for it, whoever the user is |
| build.cache | string | `""` | Container repository used as the BuildKit layer cache, e.g. `<account>.dkr.ecr.<region>.amazonaws.com/wave/cache`. Optional, but it must already exist and needs registry credentials as well when set |
| build.s3.bucket | string | `""` | Name of the S3 bucket (without `s3://`) where Wave stores the build logs and lock files, and the scan reports when scan is enabled. Required when build is enabled, unless every path is overridden with `build.logsPath`, `build.locksPath` and `scan.reportsPath` |
| build.s3.prefix | string | `"wave"` | Prefix of the Wave objects in the bucket: logs are stored under `<prefix>/build-logs`, locks under `<prefix>/build-locks` and scan reports under `<prefix>/scan-reports` |
| build.registries | object | `{}` | Credentials Wave uses to push to, and pull from, the container registries of `build.repo`, `build.cache` and the registries of the images it works with, keyed by registry host. Wave needs credentials for every registry it uses: set them here or, for registries other than the ones of `build.repo` and `build.cache`, let them come from Seqera Platform (the credentials stored there for the user of the request). Wave does not authenticate to Amazon ECR through its cloud identity: it exchanges these credentials for an ECR token, so the registry of `build.repo` must have an entry (builds fail with "Missing credentials for container repository" otherwise). For ECR, `username` and `password` are an IAM access key pair, or an IAM role ARN that Wave assumes and its external ID: the role's trust policy must allow the Wave role to call `sts:AssumeRole` (with an `sts:ExternalId` condition) and, in a separate statement without that condition, `sts:TagSession`, which EKS Pod Identity sessions require. When the ECR role is in another AWS account, the Wave role also needs both actions on it in its own policy. Provide either `username` and `password` (stored in a Secret created by the chart), or `existingSecretName` (evaluated as a template) with `existingSecretUsernameKey` and `existingSecretPasswordKey`, which default to `username` and `password`. The credentials are read from the Secrets into environment variables and passed to Wave in `MICRONAUT_APPLICATION_JSON`, nested by the dot-separated parts of the host (`wave.registries.<host>`), as environment variable names can't keep the hyphens of hosts such as `<account>.dkr.ecr.eu-west-2.amazonaws.com`. An `MICRONAUT_APPLICATION_JSON` set in `extraEnvVars` replaces it |
| build.logsPath | string | `""` | Override the location of the build logs (an S3 URI or a local path). Defaults to `s3://<build.s3.bucket>/<build.s3.prefix>/build-logs`. Evaluated as a template |
| build.locksPath | string | `""` | Override the location of the build lock files (an S3 URI or a local path). Defaults to `s3://<build.s3.bucket>/<build.s3.prefix>/build-locks`. Evaluated as a template |
| build.nodeSelector | object | `{"linux/amd64":"service=wave-build","linux/arm64":"service=wave-build-arm64","noarch":"service=wave-build"}` | Node selectors of the build, scan and mirror pods, keyed by container platform. Values are `label=value` pairs applied to your build node groups. `noarch` is required: mirror and blob cache pods are architecture independent, and get no node selector at all without it. The platform keys are optional, but Wave rejects the requests for a platform that has no key ("Unsupported container platform"), so set the key of an architecture you have no build nodes for to `null` to disable it. Set the whole value to `null` to not select nodes at all (an empty map is merged with the defaults) |
| build.jvmOpts | string | `"-XX:+UseG1GC -Xms1g -Xmx3g -XX:MaxDirectMemorySize=100m -Dio.netty.maxDirectMemory=0 -Dio.netty.allocator.type=pooled"` | JVM options of the Wave server when build is enabled. The Wave image defaults to an 850MB heap regardless of the container memory limit, and setting this variable replaces the whole default option set, so keep these flags alongside your own. Size the heap together with `resources` (see the build recommendation there) |
| build.namespace | string | `"<release namespace>-build"` | Namespace where build, scan and mirror pods run. Evaluated as a template. It defaults to the namespace of the release (`namespaceOverride` when set) with a `-build` suffix (e.g. `wave-build` for a release in `wave`), so the same release name can be installed in several namespaces of one cluster. When it equals the namespace of the release, no Namespace is created |
| build.createNamespace | bool | `true` | Create the build namespace. Disable it if the namespace already exists or is managed outside of this chart |
| build.serviceAccountName | string | `"<fullname>-build-sa"` | Name of the ServiceAccount used by build, scan and mirror pods (created in the build namespace; it needs no API permissions nor AWS identity). Defaults to `<fullname>-build-sa`. Evaluated as a template |
| mirror.enabled | bool | `false` | Enable mirror features in Wave (requires `build.enabled`) |
| scan.enabled | bool | `false` | Enable scan features in Wave (requires `build.enabled`) |
| scan.reportsPath | string | `""` | Override the location where Wave stores the scan reports (an S3 URI). Defaults to `s3://<build.s3.bucket>/<build.s3.prefix>/scan-reports`. Evaluated as a template |
| blobCache.enabled | bool | `false` | Enable blob cache features in Wave (requires `build.enabled`) |
| blobCache.bucket | string | `""` | Name of the S3 bucket (without `s3://`) where Wave stores the blob cache. Required when the blob cache is enabled |
| blobCache.region | string | `""` | AWS region of the blob cache bucket. Required when the blob cache is enabled |
| blobCache.endpoint | string | `""` | Custom S3 endpoint, for S3-compatible storage. Optional |
| blobCache.signingStrategy | string | `""` | URL signing strategy of the cached blobs, set as `wave.blob-cache.signing-strategy`. Use `aws-presigned-url` for a private S3 bucket, or `cloudflare-waf-token` for Cloudflare. Without a strategy (and without a public endpoint in front of the bucket) Wave redirects clients to an `s3://` URI they can't download. Wave only caches blobs of registries that don't redirect blob downloads: Docker Hub, Quay.io and Amazon ECR do, so nothing is cached for them |
| blobCache.accessKey | string | `""` | Access key of the blob cache bucket. Wave requires static credentials for the blob cache: IAM based authentication (IRSA or EKS Pod Identity) is not supported yet. Stored in a Secret created by the chart. Required when the blob cache is enabled, unless `existingSecretName` is set |
| blobCache.secretKey | string | `""` | Secret key of the blob cache bucket. Stored in a Secret created by the chart. Required when the blob cache is enabled, unless `existingSecretName` is set |
| blobCache.existingSecretName | string | `""` | Name of an existing Secret containing the blob cache credentials, as an alternative to `accessKey` and `secretKey`. Note: the Secret must already exist in the same namespace at the time of deployment. Evaluated as a template |
| blobCache.existingSecretAccessKeyKey | string | `"accessKey"` | Key in the existing Secret containing the access key |
| blobCache.existingSecretSecretKeyKey | string | `"secretKey"` | Key in the existing Secret containing the secret key |

### Application

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| micronautEnvironments | list | `["postgres","redis","lite"]` | List of Micronaut environments to enable. The default list includes `lite`, which selects the Wave Lite mode, but the chart may rework the list when other features are enabled: `postgres` and `redis` are always added, and when `build.enabled` is true `lite` is removed and `k8s` and `rate-limit` are added |

### Database

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| database.host | string | `""` | PostgreSQL database hostname |
| database.port | int | `5432` | PostgreSQL database port |
| database.name | string | `""` | PostgreSQL database name |
| database.username | string | `""` | PostgreSQL database username |
| database.password | string | `""` | PostgreSQL database password |
| database.existingSecretName | string | `""` | Name of an existing Secret containing credentials for the PostgreSQL database, as an alternative to the password field. Note: the Secret must already exist in the  same namespace at the time of deployment |
| database.existingSecretKey | string | `"WAVE_DB_PASSWORD"` | Key in the existing Secret containing the password for the PostgreSQL database |
| database.connectionOptions | list | `[]` | Connection options appended to the PostgreSQL JDBC URL, as a list of `key=value` strings. For the full list of supported options see: https://jdbc.postgresql.org/documentation/use/. This is how to enable TLS: `sslmode=require` encrypts the traffic without verifying the server certificate, and `sslmode=verify-full` with `sslrootcert=/path/to/ca.pem` also verifies it (mount the CA bundle with `extraVolumes` and `extraVolumeMounts`). Without an `sslmode` the driver prefers TLS but falls back to plain text. Evaluated as a template |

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
| image.repository | string | `"enterprise/wave/server"` | Container image repository |
| image.tag | string | `"{{ .chart.AppVersion }}"` | Container image tag. Defaults to the chart's appVersion (the `appVersion` field in Chart.yaml). Wave `v1.47.0` or later is required for the blob cache (`blobCache.enabled`) to work: earlier versions ignore the settings the chart sets as environment variables |
| image.digest | string | `""` | Container image digest in the format `sha256:1234abcdef` |
| image.pullPolicy | string | `"IfNotPresent"` | imagePullPolicy for the container Ref: https://kubernetes.io/docs/concepts/containers/images/#pre-pulled-images |
| image.pullSecrets | list | `[]` | List of imagePullSecrets Secrets must be created in the same namespace, for example using the .extraDeploy array Ref: https://kubernetes.io/docs/tasks/configure-pod-container/pull-image-private-registry/ |

### Service

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| service | object | `{"extraOptions":{},"extraServices":[],"http":{"name":"http","nodePort":null,"port":9090,"targetPort":9090},"type":"ClusterIP"}` | Service configuration |
| service.type | string | `"ClusterIP"` | Service type. Note: ingresses using AWS ALB require the service to be NodePort |
| service.http.name | string | `"http"` | Service name to use |
| service.http.port | int | `9090` | Service port |
| service.http.targetPort | int | `9090` | Port on the pod/container that the Service forwards traffic to (can be a number or named port, distinct from the Service's external port) |
| service.http.nodePort | string | `nil` | Service node port, only used when service.type is Nodeport or LoadBalancer Choose port between 30000-32767, unless the cluster was configured differently than default |
| service.extraServices | list | `[]` | Other services that should live in the Service object https://kubernetes.io/docs/concepts/services-networking/service/#defining-a-service |
| service.extraOptions | object | `{}` | Extra Service options to place under .spec (for example, clusterIP, loadBalancerIP, externalTrafficPolicy, externalIPs). Evaluated as a template |

### Deployment

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| initContainers | list | `[]` | Additional init containers for the pod. Evaluated as a template |
| command | list | `[]` | Override default container command (useful when using custom images) |
| args | list | `[]` | Override default container args (useful when using custom images) |
| workingDir | string | `"/work"` | Working directory for the main container process. Evaluated as a template |
| podLabels | object | `{}` | Additional labels for the pod. Evaluated as a template |
| podAnnotations | object | `{}` | Additional annotations for the pod. Evaluated as a template |
| extraOptionsSpec | object | `{}` | Extra options to place under .spec (e.g. replicas, strategy, revisionHistoryLimit, etc). Evaluated as a template |
| extraOptionsTemplateSpec | object | `{}` | Extra options to place under .spec.template.spec (e.g. nodeSelector, affinity, restartPolicy, etc). Evaluated as a template |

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
| containerSecurityContext.runAsNonRoot | bool | `true` | Boolean that requires the container to run as a non-root UID (prevents starting if UID 0) |
| containerSecurityContext.readOnlyRootFilesystem | bool | `true` | Mounts the container root filesystem read-only to prevent in-place writes or tampering |
| containerSecurityContext.capabilities | object | `{"drop":["ALL"]}` | Fine-grained Linux kernel privileges to add or drop for the container |

### Resources

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| resources | object | `{}` | Container requests and limits for different resources like CPU or memory |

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
| initContainerDependencies.waitForRedis.securityContext.runAsNonRoot | bool | `true` | Require the container to run as a non-root UID (prevents starting if UID is 0) |
| initContainerDependencies.waitForRedis.securityContext.readOnlyRootFilesystem | bool | `true` | Mount the container root filesystem read-only to prevent in-place writes or tampering |
| initContainerDependencies.waitForRedis.securityContext.capabilities | object | `{"drop":["ALL"]}` | Fine-grained Linux kernel privileges to add or drop for the container |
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
| initContainerDependencies.waitForPostgres.securityContext.runAsNonRoot | bool | `true` | Require the container to run as a non-root UID (prevents starting if UID is 0) |
| initContainerDependencies.waitForPostgres.securityContext.readOnlyRootFilesystem | bool | `true` | Mount the container root filesystem read-only to prevent in-place writes or tampering |
| initContainerDependencies.waitForPostgres.securityContext.capabilities | object | `{"drop":["ALL"]}` | Fine-grained Linux kernel privileges to add or drop for the container |
| initContainerDependencies.waitForPostgres.resources | object | `{"limits":{"memory":"100Mi"},"requests":{"cpu":"0.5","memory":"50Mi"}}` | Container requests and limits for different resources like CPU or memory |
| initContainerDependencies.waitForPostgres.extraEnvVars | list | `[]` | Additional environment variables for the init container. The special variable `MYSQL_EXTRA_ARGS` is appended verbatim to the `mysql` readiness check command, and can be used to pass TLS flags when connecting to managed MySQL services such as AWS RDS or Azure Database for MySQL that require certificate verification. Pair with `extraVolumeMounts` to mount the CA certificate into the container. Example (TLS with CA certificate mounted from a volume): extraEnvVars:   - name: MYSQL_EXTRA_ARGS     value: "--ssl-ca=/certs/ca.pem --ssl-mode=VERIFY_IDENTITY" |
| initContainerDependencies.waitForPostgres.extraVolumeMounts | list | `[]` | Additional volume mounts for the init container. Use this to mount CA certificates (e.g. from a Secret or ConfigMap populated by an extraInitContainer) so that `MYSQL_EXTRA_ARGS` can reference them. |

### Probes: Startup

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| startupProbe.enabled | bool | `false` | Enable startup probe |
| startupProbe.httpGet.path | string | `"/health"` | HTTP GET path for startup probe |
| startupProbe.httpGet.port | string | `"{{ .Values.service.http.targetPort }}"` | HTTP GET port for startup probe. Evaluated as a template |
| startupProbe.initialDelaySeconds | int | `5` | Longer initial wait to accommodate slow-starting apps |
| startupProbe.periodSeconds | int | `10` | Often set longer to avoid frequent checks while starting |
| startupProbe.timeoutSeconds | int | `3` | Can be longer to allow slow initialization responses |
| startupProbe.failureThreshold | int | `5` | Consecutive failures during startup before killing the container (instead of immediate restarts) |
| startupProbe.successThreshold | int | `1` | Number of consecutive successes required to consider startup complete and enable liveness/readiness |

### Probes: Readiness

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| readinessProbe.enabled | bool | `true` | Enable readiness probe |
| readinessProbe.httpGet.path | string | `"/health"` | HTTP GET path for readiness probe |
| readinessProbe.httpGet.port | string | `"{{ .Values.service.http.targetPort }}"` | HTTP GET port for readiness probe. Evaluated as a template |
| readinessProbe.initialDelaySeconds | int | `5` | Delay before first check (normal start timing) |
| readinessProbe.periodSeconds | int | `5` | Regular check interval during normal operation |
| readinessProbe.timeoutSeconds | int | `3` | Short timeout to detect unresponsive containers for readiness |
| readinessProbe.failureThreshold | int | `5` | Consecutive failures before marking the container Unready (no restart) |
| readinessProbe.successThreshold | int | `1` | Number of consecutive successes required to mark the container Ready after failures |

### Probes: Liveness

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| livenessProbe.enabled | bool | `true` | Enable liveness probe |
| livenessProbe.httpGet.path | string | `"/health"` | HTTP GET path for liveness probe |
| livenessProbe.httpGet.port | string | `"{{ .Values.service.http.targetPort }}"` | HTTP GET port for liveness probe. Evaluated as a template |
| livenessProbe.initialDelaySeconds | int | `5` | Delay before first check (normal start timing) |
| livenessProbe.periodSeconds | int | `10` | Regular check interval during normal operation |
| livenessProbe.timeoutSeconds | int | `3` | Short timeout to detect hung containers quickly |
| livenessProbe.failureThreshold | int | `10` | Consecutive failures before restarting the container |
| livenessProbe.successThreshold | int | `1` | Typically 1 (usually ignored) |

### Service Account

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| serviceAccount | object | `{"annotations":{},"automountServiceAccountToken":true,"create":true,"imagePullSecretNames":[],"name":""}` | Service account configuration |
| serviceAccount.create | bool | `true` | Whether to create a ServiceAccount. When `true`, the ServiceAccount named by `serviceAccount.name` is created (a `<release>-<chart>-sa` name is generated when it is unset). Set to `false` to use an existing, externally-managed ServiceAccount referenced by `serviceAccount.name`. |
| serviceAccount.name | string | `""` | Name of the ServiceAccount used by this chart's workloads. When empty, a name is generated from the release name. Applies whether the ServiceAccount is created by this chart (`create: true`) or managed externally (`create: false`). |
| serviceAccount.annotations | object | `{}` | Service account annotations. In build mode, the Wave pod needs an AWS identity to use S3 and to exchange the registry credentials for Amazon ECR tokens: with IRSA, annotate the ServiceAccount with the role (see the example below). EKS Pod Identity needs no annotation, associate the role with this ServiceAccount instead |
| serviceAccount.imagePullSecretNames | list | `[]` | Names of Secrets containing credentials to pull images from registries |
| serviceAccount.automountServiceAccountToken | bool | `true` | Automatically mount service account token |

### Ingress

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| ingress.enabled | bool | `false` | Enable ingress for Wave |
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
