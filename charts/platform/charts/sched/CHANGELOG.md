# Changelog

All notable changes to this chart will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.1.0] - 2026-12-14

### Removed

- `cloudinfoEndpoint`: Seqera doesn't ship CloudInfo for customers to host, so the chart no longer
  offers pointing sched at another one. sched reads instance types and prices from
  `https://cloudinfo.seqera.io`.

## [1.0.0] - 2026-12-11

### Added

- First release of the `sched` chart (`appVersion` `v0.138.0`), which deploys Seqera Intelligent
  Compute's scheduler. It is usually deployed through the parent `platform` chart with
  `sched.enabled`. Preview: Seqera doesn't publish the sched image for self-hosted installs yet,
  and the chart's values may still change in a minor release.
- `platform.url` (default `https://<global.platformExternalDomain>`): sched accepts Platform tokens
  issued by `<url>/api`. `platform.jwksUrl` reaches Platform's backend inside the cluster.
- `lake.*`: the bucket or container (`s3://`, `az://`, `gs://`) sched keeps its availability
  history and per-task samples in, required unless `lake.enabled` is `false`.
- `management.port` (default `7071`): sched serves its management endpoints (health, metrics and
  endpoints describing its internals) only on this port, which neither the Service nor the Ingress
  routes, since it answers them without authentication. The probes call it on the pod.
- `metrics.enabled` (off by default) serves `/prometheus` and `/metrics` on `management.port`.
- `metrics.serviceMonitor.*` (off by default): a Prometheus Operator ServiceMonitor that scrapes
  `/prometheus`, through a headless Service that exposes only `management.port`.
- `networkPolicy.*` (on by default): a NetworkPolicy that admits anyone to sched's API and only
  `networkPolicy.managementFrom` to `management.port`.
- The pods meet the `restricted` Pod Security Standard (`allowPrivilegeEscalation: false`,
  `seccompProfile: RuntimeDefault`, `runAsGroup: 101`), wait-for init containers included. On
  OpenShift, `global.compatibility.openshift.adaptSecurityContext` (default `auto`) leaves their
  user and group to the `restricted-v2` SCC.
- `podAntiAffinityPreset` (default `soft`) spreads the pods across nodes.
- `resources` defaults to what Seqera runs sched with: 200m CPU and 1.5 GiB requested, and a 2 GiB
  memory limit.
- The pods don't mount a ServiceAccount token (`serviceAccount.automountServiceAccountToken:
  false`), since sched never calls the Kubernetes API.
- The Service selects sched's pods by chart name and release, so two releases in one namespace
  don't share pods.
