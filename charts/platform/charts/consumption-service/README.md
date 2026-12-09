# consumption-service

Consumption service for Seqera Platform budgets and Seqera AI usage

![Version: 1.0.0](https://img.shields.io/badge/Version-1.0.0-informational?style=flat-square) ![Type: application](https://img.shields.io/badge/Type-application-informational?style=flat-square) ![AppVersion: v1.1.0](https://img.shields.io/badge/AppVersion-v1.1.0-informational?style=flat-square)

Some basic familiarity with Helm is assumed. If you are new to Helm, please refer to the [Helm documentation](https://helm.sh/docs/).
We recommend reading through the `values.yaml` file to understand the configuration options available for the chart. Each entry is documented with `# --` comments describing its purpose and usage. Other annotations are used to automatically generate the README files and can be ignored:
- `# @section` — groups related values under a heading in the generated README
- `# @default` — documents a default value that is computed in the templates rather than set literally in `values.yaml`

## Requirements and configuration

The consumption service records usage and enforces budgets for Seqera Platform and Seqera AI. Platform reaches it inside the cluster only, so the chart has no Ingress. It is usually deployed through the parent `platform` chart by setting `consumption-service.enabled: true`, which also configures Platform (and, with `agent-backend.consumption.enabled`, the Seqera AI backend) to use it.

Note that the Seqera charts do not automatically set `cr.seqera.io` as the registry where to pull images from, as we want to encourage users to use their own registries to improve reliability: instructions are available to [vendor the Seqera container images to your private registry](https://docs.seqera.io/platform-enterprise/enterprise/configuration/mirroring). We also recommend [vendoring the Seqera charts](https://github.com/seqeralabs/helm-charts/blob/master/VENDORING.md).

The required values to set in order to have a working installation are:
- A MySQL 8.0.24+ or MariaDB 10.11+ database under `.database`, as Seqera Platform supports: `.database.dialect` (`mysql`, the default, or `mariadb`), `.database.host`, `.database.username`, and the password at `.database.password` (or reference an existing Secret with `.database.existingSecretName`). Create the database set at `.database.name` (default `consumption`) before installing, and grant the user all privileges on it. It can be on the server Seqera Platform uses, but it must be its own database, not Platform's. The database migration init container then creates the tables in it.
- The Seqera Platform Service connection details under `.global.platformServiceAddress` and `.global.platformServicePort`, used to fetch the keys Platform signs its tokens with. When deploying this subchart as part of the parent `platform` umbrella chart, these values are inherited automatically from the parent chart's `global` section.
- The domain where Seqera Platform is accessible, set at `.global.platformExternalDomain`. The service only accepts tokens issued by `https://<platformExternalDomain>/api`; override `.platform.issuers` if Platform's OIDC issuer differs.
- Container registry credentials under the `.global.imageCredentials` section (can be the credentials for `cr.seqera.io` or your private registry where you vendored the images to).
  Alternatively, to avoid storing sensitive credentials in the values file, you can create a Kubernetes Secret containing the credentials and reference it in the `.global.imageCredentialsSecrets` value. Refer to [the Kubernetes docs](https://kubernetes.io/docs/tasks/configure-pod-container/pull-image-private-registry/#create-a-secret-by-providing-credentials-on-the-command-line) to create a Kubernetes Secret to store image pull credentials.
- Define appropriate resources for each component, look for `resources` sections in the `values.yaml` file, sane defaults are recommended in a comment; more details [here](https://github.com/seqeralabs/helm-charts/blob/master/charts/platform/docs/resources.md).

The Helm chart comes with several requirement checks that will validate the provided configuration before proceeding with the installation.

By default the chart selects the application images defined in the `appVersion` field of the `Chart.yaml` file, currently set as `v1.1.0`.

When a sensitive value is required (e.g. the database password, the Seqera license key), you can either provide it directly in the values file or reference an existing Kubernetes Secret containing the value. The key names to use in the provided Secret are specified in the values file comments.
Sensitive values provided as plain text by the user are always stored in a Kubernetes Secret created by the chart. When an external Secret is used instead, the chart instructs the components to read the sensitive value from the external Secret directly, without further storing copies of the sensitive value in the chart-created Secret.
Refer to [this example](https://github.com/seqeralabs/helm-charts/tree/master/charts/platform/examples/passwords-from-secrets) for a demonstration of how to create a Kubernetes Secret to store sensitive values.

## Installing the chart

To install the chart:

1. Download the default values file:
   ```console
   helm show values oci://public.cr.seqera.io/charts/consumption-service --version 1.0.0 > values.yaml
   ```
2. Edit `values.yaml` to match your environment. We recommend removing entries whose defaults you don't need to override — this keeps your configuration file focused and easier to maintain across upgrades.
3. Install the chart with the release name `my-release`:
   ```console
   helm install my-release oci://public.cr.seqera.io/charts/consumption-service \
     --version 1.0.0 \
     --namespace my-namespace \
     --create-namespace \
     -f values.yaml
   ```

For a list of available chart versions, see the chart repository: https://public.cr.seqera.io/repo/charts/consumption-service

### Alternative: installing from the Helm repository

Charts are also published to a traditional Helm repository. This can be useful in environments where pulling from OCI registries is restricted:

```console
helm repo add seqeralabs https://seqeralabs.github.io/helm-charts
helm repo update
helm install my-release seqeralabs/consumption-service \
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
| global.platformExternalDomain | string | `"example.com"` | Domain where Seqera Platform listens. Used to build the default `platform.issuers` |
| global.platformServiceAddress | string | `""` | Seqera Platform Service name: can be the internal Kubernetes hostname or an external ingress hostname. Evaluated as a template. Used to build the default `platform.jwksUrl`. Required when deploying this subchart standalone. When deploying as part of the parent `platform` umbrella chart, this value is inherited from the parent chart's `global` section |
| global.platformServicePort | int | `nil` | Seqera Platform Service port. Used to build the default `platform.jwksUrl`. Required when deploying this subchart standalone. When deploying as part of the parent `platform` umbrella chart, this value is inherited from the parent chart's `global` section |

### Global: Image Credentials

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| global.imageCredentials | list | `[]` | Optional credentials to log in and fetch images from a private registry. These credentials are shared with all the subcharts automatically |
| global.imageCredentialsSecrets | list | `[]` | Optional list of existing Secrets containing image pull credentials to use for pulling images from private registries. These Secrets are shared with all the subcharts automatically |

### Image

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| image.registry | string | `""` | Container image registry |
| image.repository | string | `"enterprise/consumption-service/server"` | Container image repository |
| image.tag | string | `{{ .Chart.AppVersion }}` | Container image tag. Defaults to the chart's appVersion (the `appVersion` field in `Chart.yaml`) |
| image.digest | string | `""` | Container image digest in the format `sha256:1234abcdef` |
| image.pullPolicy | string | `"IfNotPresent"` | imagePullPolicy for the container Ref: https://kubernetes.io/docs/concepts/containers/images/#pre-pulled-images |
| image.pullSecrets | list | `[]` | List of imagePullSecrets Secrets must be created in the same namespace, for example using the .extraDeploy array Ref: https://kubernetes.io/docs/tasks/configure-pod-container/pull-image-private-registry/ |

### Database Migration Init Container

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| migrateDb.image.registry | string | `""` | Container image registry for the database migration init container |
| migrateDb.image.repository | string | `"enterprise/consumption-service/migrate-db"` | Container image repository for the database migration init container |
| migrateDb.image.tag | string | `{{ .Chart.AppVersion }}` | Container image tag for the database migration init container. Defaults to the chart's appVersion (the `appVersion` field in `Chart.yaml`) |
| migrateDb.image.digest | string | `""` | Container image digest in the format `sha256:1234abcdef` |
| migrateDb.image.pullPolicy | string | `"IfNotPresent"` | imagePullPolicy for the database migration init container |
| migrateDb.resources | object | `{}` | Container requests and limits for the database migration init container |

### Consumption Service

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| micronautEnvironments | list | `[]` | Additional Micronaut environments to activate. The database's, `mysql` or `mariadb` after `database.dialect`, is always active. Add `prometheus` to expose metrics at `/prometheus` on the container port |

### Database

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| database.dialect | string | `"mysql"` | Database server: `mysql` (MySQL 8.0.24 or later, Aurora MySQL 3 included) or `mariadb` (MariaDB 10.11 or later), as Seqera Platform supports. It picks the JDBC URL scheme and the Micronaut environment, and must match the server: the database migration init container and the service refuse to run against the other kind |
| database.host | string | `""` | Database hostname. Can be the server Seqera Platform uses. Evaluated as a template |
| database.port | int | `3306` | Database port |
| database.name | string | `"consumption"` | Database the consumption service keeps its tables in. Create it before installing, and grant the user all privileges on it. It must be its own database, not Seqera Platform's: both record their migrations in a `MIGTOOL_HISTORY` table. Lowercase letters, digits and underscores only, as the service names it in its SQL. Evaluated as a template |
| database.username | string | `""` | Database username. Evaluated as a template |
| database.password | string | `""` | Database password |
| database.existingSecretName | string | `""` | Name of an existing Secret containing credentials for the database, as an alternative to the password field. Note: the Secret must already exist in the same namespace at the time of deployment |
| database.existingSecretKey | string | `"CONSUMPTION_DB_PASSWORD"` | Key in the existing Secret containing the password for the database |
| database.connectionOptions | list | `[]` | Connection options to add to the JDBC URL, which the MariaDB driver (MariaDB Connector/J 3.x) reads for both servers. With `dialect: mysql` the chart adds `permitMysqlScheme=true`, and `sslMode=trust` unless you set an `sslMode`: TLS that encrypts without verifying the server's certificate. MySQL 8 servers, RDS and Aurora offer TLS by default, and without it MySQL refuses the driver's login of a `caching_sha2_password` user after every server restart. To verify the certificate, set `sslMode=verify-full` (with `serverSslCert` when the server's CA isn't in the JVM's trust store). On a MySQL server without TLS, set `sslMode=disable` and `allowPublicKeyRetrieval=true`. On MariaDB, add `sslMode` to use TLS. For the full list of options see: https://mariadb.com/docs/connectors/mariadb-connector-j/about-mariadb-connector-j |

### Platform

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| platform.jwksUrl | string | `"{{ printf \"http://%s:%s/.well-known/jwks.json\" (tpl .Values.global.platformServiceAddress .) (toString .Values.global.platformServicePort) }}"` | Seqera Platform's JWKS endpoint, used to verify the tokens Platform signs for the consumption service. Evaluated as a template |
| platform.jwksCacheExpiration | int | `300` | How long to cache the fetched JWKS key set, in seconds |
| platform.issuers | string | `"{{ printf \"https://%s/api\" (tpl .Values.global.platformExternalDomain .) }}"` | Seqera Platform's OIDC issuer, as declared in its `/.well-known/openid-configuration`. The consumption service only accepts tokens with this `iss` claim. Comma-separated when Platform has several. Evaluated as a template |

### Service

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| service.type | string | `"ClusterIP"` | Service type |
| service.http.name | string | `"http"` | Service port name |
| service.http.port | int | `80` | Service port |
| service.http.targetPort | int | `8085` | Port on the pod/container that the Service forwards traffic to |
| service.http.nodePort | string | `nil` | Service node port, only used when service.type is NodePort or LoadBalancer |
| service.extraOptions | object | `{}` | Extra Service options to place under .spec (e.g. clusterIP, loadBalancerIP, etc). Evaluated as a template |

### Deployment

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| initContainers | list | `[]` | Additional init containers for the pod. Evaluated as a template |
| command | list | `[]` | Override default container command |
| args | list | `[]` | Override default container args |
| podLabels | object | `{}` | Additional labels for the pod. Evaluated as a template |
| podAnnotations | object | `{}` | Additional annotations for the pod. Evaluated as a template |
| extraOptionsSpec | object | `{}` | Extra options to place under .spec (e.g. replicas, strategy, revisionHistoryLimit, etc). Evaluated as a template |
| extraOptionsTemplateSpec | object | `{}` | Extra options to place under .spec.template.spec (e.g. nodeSelector, affinity, restartPolicy, etc). Evaluated as a template |
| extraEnvVars | list | `[]` | Extra environment variables to set on the consumption service and its database migration init container, so an override such as `CONSUMPTION_DB_URL` applies to both |
| extraEnvVarsCMs | list | `[]` | List of ConfigMaps containing extra env vars, for the service and its database migration |
| extraEnvVarsSecrets | list | `[]` | List of Secrets containing extra env vars, for the service and its database migration |
| extraVolumes | list | `[]` | List of volumes to add to the deployment (evaluated as template). Requires setting `extraVolumeMounts` |
| extraVolumeMounts | list | `[]` | List of volume mounts to add to the container (evaluated as template). Normally used with `extraVolumes` |
| resources | object | `{}` | Container requests and limits for different resources like CPU or memory |

### Deployment: Pod Security Context

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| podSecurityContext.enabled | bool | `true` | Enable pod Security Context |
| podSecurityContext.fsGroup | int | `101` | Sets the GID that Kubernetes will apply to mounted volumes and created files so processes in the pod can share group-owned access |

### Deployment: Container Security Context

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| containerSecurityContext.enabled | bool | `true` | Enable container Security Context |
| containerSecurityContext.runAsUser | int | `101` | UID the container processes run as (overrides container image default) |
| containerSecurityContext.runAsNonRoot | bool | `true` | Require the container to run as a non-root UID (prevents starting if UID is 0) |
| containerSecurityContext.readOnlyRootFilesystem | bool | `true` | Mount the container root filesystem read-only to prevent in-place writes or tampering |
| containerSecurityContext.allowPrivilegeEscalation | bool | `false` | Disallow a process from gaining more privileges than its parent |
| containerSecurityContext.capabilities | object | `{"drop":["ALL"]}` | Fine-grained Linux kernel privileges to add or drop for the container |

### Init Container Dependencies

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| initContainerDependencies.enabled | bool | `true` | Enable init containers that coordinate startup dependencies |

### Init Container Dependencies: Wait for MySQL

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| initContainerDependencies.waitForMySQL.enabled | bool | `true` | Enable wait for the MySQL or MariaDB database before migrating it and starting the main container |
| initContainerDependencies.waitForMySQL.image.registry | string | `""` | Override default wait for MySQL init container image |
| initContainerDependencies.waitForMySQL.image.repository | string | `"mysql"` | Init container image repository |
| initContainerDependencies.waitForMySQL.image.tag | string | `"8.4"` | Init container image tag |
| initContainerDependencies.waitForMySQL.image.digest | string | `""` | Init container image digest in the format `sha256:1234abcdef` |
| initContainerDependencies.waitForMySQL.image.pullPolicy | string | `"IfNotPresent"` | imagePullPolicy for the init container |
| initContainerDependencies.waitForMySQL.securityContext.runAsUser | int | `101` | UID the container processes run as (overrides container image default) |
| initContainerDependencies.waitForMySQL.securityContext.runAsNonRoot | bool | `true` | Require the container to run as a non-root UID (prevents starting if UID is 0) |
| initContainerDependencies.waitForMySQL.securityContext.readOnlyRootFilesystem | bool | `true` | Mount the container root filesystem read-only to prevent in-place writes or tampering |
| initContainerDependencies.waitForMySQL.securityContext.capabilities | object | `{"drop":["ALL"]}` | Fine-grained Linux kernel privileges to add or drop for the container |
| initContainerDependencies.waitForMySQL.resources | object | `{"limits":{"memory":"100Mi"},"requests":{"cpu":"0.5","memory":"50Mi"}}` | Container requests and limits for different resources like CPU or memory |
| initContainerDependencies.waitForMySQL.extraEnvVars | list | `[]` | Additional environment variables for the init container. The special variable `MYSQL_EXTRA_ARGS` is appended verbatim to the `mysql` readiness check command, and can be used to pass TLS flags when connecting to managed MySQL services such as AWS RDS or Azure Database for MySQL that require certificate verification. Pair with `extraVolumeMounts` to mount the CA certificate into the container. Example (TLS with CA certificate mounted from a volume): extraEnvVars:   - name: MYSQL_EXTRA_ARGS     value: "--ssl-ca=/certs/ca.pem --ssl-mode=VERIFY_IDENTITY" |
| initContainerDependencies.waitForMySQL.extraVolumeMounts | list | `[]` | Additional volume mounts for the init container. Use this to mount CA certificates (e.g. from a Secret or ConfigMap populated by an extraInitContainer) so that `MYSQL_EXTRA_ARGS` can reference them. |

### Startup Probe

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

### Readiness Probe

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

### Liveness Probe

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
| serviceAccount.annotations | object | `{}` | Service account annotations |
| serviceAccount.imagePullSecretNames | list | `[]` | Names of Secrets containing credentials to pull images from registries |
| serviceAccount.automountServiceAccountToken | bool | `true` | Automatically mount service account token |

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
