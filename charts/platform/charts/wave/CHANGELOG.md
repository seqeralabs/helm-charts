# Changelog

All notable changes to this chart will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-11-25

First stable release, adding the Wave build features (on-demand container builds, mirroring and
scanning). All of them are disabled by default, so existing installs are not affected. Enabling them
requires additional AWS infrastructure: see
[Enable Wave builds](https://docs.seqera.io/wave/install/aws-build) in the Seqera documentation.

### Added

- Added support for `global.podLabels` and `global.podAnnotations`: when set (typically inherited
  from the parent `platform` chart's `global` section), they are merged into this chart's pod
  template. The chart's local `podLabels`/`commonLabels` and `podAnnotations`/`commonAnnotations`
  win on key collision. `global.podLabels` is applied to the pod template only, never to the
  immutable Deployment selector, so it can be changed without breaking `helm upgrade`.
- `build.enabled` (plus `mirror.enabled`, `scan.enabled` and `blobCache.enabled` toggles) to enable the Wave build
  features. Build mode is AWS-only: it requires an Amazon EKS cluster and an Amazon EFS file system
  (`build.awsEfsId`) for the shared build workspace.
- An example of a Wave build installation on AWS (`examples/build`): a Terraform file for the
  infrastructure (EFS with an access point, ECR, S3, IAM and the EKS Pod Identity association), the
  matching Helm values and a step-by-step README.
- `build.awsEfsAccessPointId` to mount an EFS access point instead of the root of the file system.
  The root of a new EFS file system is owned by root with mode 755, so Wave (UID 101) can't write
  to it: an access point with POSIX user `101:101` fixes it without a root container.
- A build namespace (`build.namespace`, default `<release namespace>-build`, created by the chart unless
  `build.createNamespace` is `false` or it is the release namespace, and derived from
  `namespaceOverride` when set) and a ServiceAccount in it
  (`build.serviceAccountName`, default `<fullname>-build-sa`) for build, scan and mirror
  pods.
- A namespaced `Role` and `RoleBinding` in the build namespace, allowing the Wave ServiceAccount to
  manage build pods and jobs there (and nothing else: unlike the Seqera documentation, the `Role` does
  not grant read access to ConfigMaps and Secrets).
- A `PersistentVolume` and `PersistentVolumeClaim` in both the Wave and
  the build namespaces, for the shared ReadWriteMany build workspace. The claim must exist in both
  namespaces, otherwise build, scan and mirror pods stay `Pending`. `build.awsEfsId` is required
  when `build.enabled` is `true`. The cluster-scoped `PersistentVolume` names
  include the release namespace, so the same release name can be installed in several namespaces
  of one cluster (use a separate EFS file system for each installation).
- When `build.enabled` is `true`, the build workspace claim is mounted in the Wave pod at
  `/efs/wave/build`, and the Micronaut environments become `postgres,redis,k8s,rate-limit`: `lite`
  is dropped, `k8s` enables the in-cluster build client and `rate-limit` is enabled as in the Seqera
  documentation.
- Build settings, passed to Wave as environment variables: `build.repo` (required) and `build.cache`,
  the S3 location of the build logs and locks (`build.s3.bucket`, required, and `build.s3.prefix`,
  overridable with `build.logsPath` and `build.locksPath`) and `build.nodeSelector`, with the
  `service=wave-build` defaults of the Seqera documentation. The build namespace, ServiceAccount and
  workspace claim are passed to Wave automatically. Missing required values fail the installation
  with a validation message. Only the `noarch` key of `build.nodeSelector` is required: set the
  `linux/amd64` or `linux/arm64` key to `null` for an architecture without build nodes (Wave then
  rejects the requests for that platform).
- The S3 buckets (`build.s3.bucket`, `blobCache.bucket`) can be given as a name or as an `s3://` URI.
- `build.registries`, the credentials Wave uses for the container registries of `build.repo`,
  `build.cache` and the images it works with, keyed by registry host. Provide `username` and
  `password`, stored in the chart Secret, or reference an existing Secret with `existingSecretName`
  (and optionally `existingSecretUsernameKey` and `existingSecretPasswordKey`): the credentials
  are read from a Secret into environment variables and passed to Wave in
  `MICRONAUT_APPLICATION_JSON`, nested by the dot-separated parts of the host as Wave expects, so
  hosts with a hyphen such as an ECR host of the `eu-west-2` region work. They are never stored in
  the ConfigMap. The registries of `build.repo`
  and `build.cache` (unless it is an S3 path) must have an entry, with `docker.io` for a repository
  without a registry host, otherwise the installation fails with a validation message.
  The credentials of other registries must be set there too, or come from Seqera Platform (the
  credentials stored there for the user of the request).
  For ECR, the role Wave assumes must trust the Wave role for `sts:AssumeRole` (with the external ID)
  and `sts:TagSession` (in a separate statement, without the external ID condition). The Wave role
  needs both actions in its own policy only when the ECR role is in another AWS account.
- `blobCache.enabled` now enables the Wave blob cache, which requires `build.enabled`, with its S3
  storage in `blobCache.bucket`, `blobCache.region` and the optional `blobCache.endpoint`. Wave needs
  static credentials for it: provide `blobCache.accessKey` and `blobCache.secretKey`, stored in the
  chart Secret, or an existing Secret with `blobCache.existingSecretName` (and optionally
  `existingSecretAccessKeyKey` and `existingSecretSecretKeyKey`). The credentials reach Wave as
  environment variables read from a Secret, and are never stored in the ConfigMap.
- `blobCache.signingStrategy` to set `wave.blob-cache.signing-strategy` (`aws-presigned-url` for a
  private S3 bucket). Without it, Wave redirects clients to an `s3://` URI they can't download. Wave
  only caches blobs of registries that serve them directly: Docker Hub, Quay.io and Amazon ECR
  redirect blob downloads, so nothing is cached for them.
- `mirror.enabled` and `scan.enabled` now enable mirroring and security scanning, both of which
  require `build.enabled`. The chart always sets both flags explicitly in build mode, because Wave
  enables mirroring by default. The scan reports are stored under `<build.s3.prefix>/scan-reports` in
  `build.s3.bucket`, overridable with `scan.reportsPath`. Invalid combinations fail the installation
  with a validation message.
- `build.jvmOpts` to set the Wave server `WAVE_JVM_OPTS` when build is enabled. The image defaults
  to an 850MB heap regardless of the container limit, so the default sets a 3GB maximum heap, to be
  used with the 4Gi memory limit recommended in `values.yaml` for build mode.
- `database.connectionOptions` to append options to the PostgreSQL JDBC URL, for example to
  require TLS with `sslmode=require`, or to verify the server certificate with `sslmode=verify-full`
  and `sslrootcert`.

### Changed

- Updated `appVersion` to `v1.48.1`. **Wave `v1.47.0` or later is required for the blob cache to work**:
  earlier versions ignore the blob cache settings that the chart sets as environment variables, so
  with an older `image.tag` the blob cache is silently not enabled.
- Documented the AWS identity the Wave pod needs in build mode, with IRSA (through
  `serviceAccount.annotations`) or EKS Pod Identity, in the README, the `serviceAccount.annotations`
  value and the standalone example.
- Documented the build features in the README and the standalone example, and grouped all the `build`
  values under a "Build" section.
- The recommended build mode `resources` (in `values.yaml` and the examples) set a memory limit and no
  CPU limit, like the rest of the chart, see `docs/resources.md` of the platform chart.
- The standalone example now sets `global.waveDomain` only: `global.platformExternalDomain` is needed
  just to connect Wave to a Seqera Platform.

### Removed

- **BREAKING**: `database.enableTls` was removed in favor of `database.connectionOptions`. It never
  had any effect, so a connection configured with it was not encrypted. The values schema does not
  reject unknown values, so delete it from your values file. To encrypt the connection, set
  `database.connectionOptions: [sslmode=require]`, or `sslmode=verify-full` with `sslrootcert` to
  also verify the server certificate.

## [0.6.2] - 2026-10-30

### Changed

- Updated `appVersion` to `v1.42.2`.

## [0.6.1] - 2026-10-16

### Changed

- Updated `appVersion` to `v1.41.0`.

## [0.6.0] - 2026-10-13

### Changed

- Updated `appVersion` to `v1.40.2`.

## [0.5.4] - 2026-09-15

### Changed

- Bump the `wave` app image to `v1.38.0`.

## [0.5.3] - 2026-09-14

### Added

- `redis.database` value to select a Redis logical database index. When set to a non-zero value it
  is appended as the path segment of the rendered `REDIS_URI` (e.g. `redis://host:6379/4`), which is
  the mechanism Wave (via Micronaut/Lettuce) uses to select a logical database. This lets Wave share
  a Redis instance with other Platform components without colliding on keys. Setting index `0` (the
  default) renders the URI exactly as before, so upgrades are a no-op for existing installs.

  The value had previously been present but inert (never referenced by any template) and was then
  accidentally dropped from `values.yaml` in wave 0.3.0, leaving an orphaned doc comment behind.

### Fixed

- The `redis.enableTls` description in `values.schema.json` no longer carries the stray
  `Redis database index` text that had been absorbed from the orphaned comment.

## [0.5.2] - 2026-08-06

### Added

- Document `global.imageRegistry` as the supported registry override for all container images.

### Fixed

- `ingress.extraHosts` path entries that define neither `portName` nor `portNumber` now fail
  rendering with a clear error instead of silently producing an invalid `port.number: 0` backend.
  The port block is now rendered via the shared `seqera.ingress.backend` helper from `seqera-common`.

## [0.5.1] - 2026-07-24

### Changed

- Bump wave image to `v1.37.0`.

## [0.5.0] - 2026-07-20

### Added

- `ingress.extraHosts[].paths[].portName` as an alternative to `portNumber`, for referencing ALB
  annotation-based actions (for example `portName: use-annotation`). Takes precedence over
  `portNumber` when both are set.

### Fixed

- `WAVE_SERVER_URL` in the ConfigMap is now derived from `global.waveDomain` instead of
  `global.platformExternalDomain`, so it points at the Wave subdomain (for example
  `https://wave.<platformExternalDomain>`) used for container pulls.
- The Redis password Secret key now defaults to `REDIS_PASSWORD` (matching the key the chart's
  Secret writes and the documented default for `redis.existingSecretKey`) instead of
  `WAVE_REDIS_PASSWORD`. Previously the deployment's `secretKeyRef` pointed at `WAVE_REDIS_PASSWORD`
  while the chart-managed Secret stored the value under `REDIS_PASSWORD`, so setting
  `redis.password` inline caused the pod to fail to start with `CreateContainerConfigError`.

## [0.4.0] - 2026-07-17

### Added

- Added `serviceAccount.create` (default `true`) to control whether the chart creates its
  ServiceAccount. When `true`, the ServiceAccount named by `serviceAccount.name` is created (or a
  generated `<release>-<chart>-sa` name when unset), so a custom ServiceAccount name can now be
  created rather than only referenced.

### Changed

- Allow image `tag` fields to be specified as either a string or a number in `values.schema.json`,
  so an unquoted numeric tag (for example `tag: 8.4`) no longer fails schema validation.
- **BREAKING**: `serviceAccount.name` no longer suppresses ServiceAccount creation. Previously,
  setting `serviceAccount.name` caused the chart to skip creating a ServiceAccount and reference an
  existing one instead. Creation is now gated solely on `serviceAccount.create` (default `true`).
  Migration: if you set `serviceAccount.name` to reference an externally-managed ServiceAccount,
  also set `serviceAccount.create: false` to preserve the previous behaviour.

## [0.3.0] - 2026-07-07

### Changed

- Added `examples/standalone.yaml` with a minimal values file for deploying this chart independently.
- Bumped `appVersion` to `v1.35.0`.
- Refresh deployment snapshot after `platformServiceAddress` requirement (#131).
- Annotated `values.yaml` with `# @section` markers and switched `README.md.gotmpl` to a per-section Markdown loop, grouping the generated values table by area instead of one flat list.
- Revamp README documentation.

### Removed

- **BREAKING**: Removed `global.azure.images` image overrides for the `wave` container, its
  `touch-config-file` init container, and the `waitForPostgres`/`waitForRedis` init containers.
  Deployments now resolve images through `common.images.image` only.
- Bumped `seqera-common` dependency to `3.x.x`.

## [0.2.7] - 2026-06-24

### Added

- Add ArtifactHub annotations: license, links, and sign key.

## [0.2.6] - 2026-06-11

### Added

- Add chart icon.
- Auto-infer types for JSON schema values file.

## [0.2.5] - 2026-06-10

### Added

- Include Helm values JSON schema.

## [0.2.4] - 2026-06-01

### Changed

- Bump bitnami/common dependency to 2.40.0.

## [0.2.3] - 2026-05-15

### Changed

- Rename `redis.db` to `redis.database` for consistency with other charts (value was not actually referenced in any wave template yet).

## [0.2.2] - 2026-05-13

### Changed

- Update image path to `cr.seqera.io/enterprise/wave/server`.

## [0.2.1] - 2026-05-12

### Changed

- Update image paths in the README and values.yaml - the chart does not hardcode `cr.seqera.io` as the registry, customers are invited to vendor the images to their private registry as well as the charts.

## [0.2.0] - 2026-05-05

- **Enhancement**: allow global configuration of Ingress options. A new `global.ingress` block (`enabled`, `path`, `defaultPathType`, `ingressClassName`, `annotations`, `extraLabels`, `tls`) lets cluster-wide Ingress defaults be set once at the parent and propagate to every subchart, removing the need to repeat controller-wide config per subchart. `enabled` is OR-merged; scalar fields fall back to global when local is unset; `annotations` and `extraLabels` are merged with local winning on key collision; `tls` is concatenated (useful for a single wildcard certificate across all services).
- Add `seqera.ingress.host` template helper in each chart's `_helpers.tpl` returning that chart's primary domain. Lets users write `external-dns.alpha.kubernetes.io/hostname: '{{ include "seqera.ingress.host" . }}'` once in `global.ingress.annotations` and have it resolve to the correct host per chart at render time, without hard-coding hostnames.
- Add `docs/conventions/ingress.md` documenting the Ingress conventions used across charts.

### Changed

- Update bitnami/common to 2.39.0
- **BREAKING**: Default `ingress.defaultPathType` is now `Prefix` (was `ImplementationSpecific`). With the previous default and the chart's default `path: "/"`, routing behavior depended on the ingress controller — NGINX treated it as a prefix match, AWS ALB required `/*` for the same effect, GKE applied its own interpretation. The result was the same chart and values producing different routing across clusters. `Prefix` is part of the Kubernetes Ingress spec and produces consistent prefix-match semantics across NGINX, Traefik, AWS ALB, and most modern controllers, giving users a predictable out-of-the-box experience. Users whose controller still requires `ImplementationSpecific` (e.g. older GKE) can set `global.ingress.defaultPathType: ImplementationSpecific` once at the parent.

## [0.1.2] - 2026-04-30

### Changed

- Bump `seqera-common` dependency to 2.1.2 (Redis init container log message now reports `auth set` or `auth not set`)

## [0.1.1] - 2026-04-30

### Changed

- Bump `seqera-common` dependency to 2.1.1 (Redis init container no longer logs the password)

## [0.1.0] - 2026-04-09

### Added

- Initial release of Wave chart
