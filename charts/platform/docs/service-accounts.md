<!--
 Copyright (c) 2025 - 2026 Seqera Labs
 All rights reserved.

 SPDX-License-Identifier: Apache-2.0
-->

# ServiceAccounts

This document lists every Kubernetes `ServiceAccount` the Seqera Platform chart (and its subcharts)
can create, explains how their names are derived, how naming changes between releases, and how to
control creation and naming with the `serviceAccount.*` values.

## Summary

Each chart and subchart owns **exactly one** `ServiceAccount`, rendered from its own
`templates/serviceaccount.yaml`. Workloads never define ServiceAccounts inline — they only
reference one via `serviceAccountName`. A subchart's ServiceAccount is only created when that
subchart is enabled (via its `*.enabled` condition in the parent `Chart.yaml`). The only exception is
`wave` with `wave.build.enabled`, which also creates a ServiceAccount for its build pods, see
[Wave build ServiceAccount](#wave-build-serviceaccount).

| Chart / subchart        | Enabled by                       | Generated ServiceAccount name¹    | Workloads that use it                          |
| ----------------------- | -------------------------------- | --------------------------------- | ---------------------------------------------- |
| `platform` (parent)     | always                           | `<release>-platform-sa`           | backend, cron, frontend Deployments            |
| `studios`               | `studios.enabled`                | `<release>-studios-sa`            | server StatefulSet, proxy Deployment           |
| `wave`                  | `wave.enabled`                   | `<release>-wave-sa`               | wave Deployment                                |
| `wave` (build pods)     | `wave.build.enabled`             | `<release>-wave-build-sa`         | build, scan and mirror pods created by Wave²   |
| `mcp`                   | `mcp.enabled`                    | `<release>-mcp-sa`                | mcp Deployment                                 |
| `agent-backend`         | `agent-backend.enabled`          | `<release>-agent-backend-sa`      | agent-backend Deployment                       |
| `pipeline-optimization` | `pipeline-optimization.enabled`  | `<release>-pipeline-optimization-sa` | pipeline-optimization Deployment            |

¹ Default name when `serviceAccount.name` is unset. See [How names are generated](#how-names-are-generated).

² Created in the Wave build namespace, see [Wave build ServiceAccount](#wave-build-serviceaccount).

For a release named `platform` with every subchart enabled, the full set of created ServiceAccounts is:

```
platform-platform-sa
platform-studios-sa
platform-wave-sa
platform-wave-build-sa    # only when wave.build.enabled, in the Wave build namespace
platform-mcp-sa
platform-agent-backend-sa
platform-pipeline-optimization-sa
```

## Controlling creation and naming

Two values drive the behaviour, and they are independent:

| Value                    | Default | Purpose                                                                 |
| ------------------------ | ------- | ----------------------------------------------------------------------- |
| `serviceAccount.create`  | `true`  | Whether this chart creates the ServiceAccount.                          |
| `serviceAccount.name`    | `""`    | The name to use (created and/or referenced). Generated when empty.      |

Behaviour matrix:

| `create` | `name`      | Result                                                                                |
| -------- | ----------- | ------------------------------------------------------------------------------------- |
| `true`   | `""`        | Chart creates `<release>-<chart>-sa`; workloads reference it. **(default)**           |
| `true`   | `my-sa`     | Chart creates a ServiceAccount named `my-sa`; workloads reference `my-sa`.            |
| `false`  | `""`        | Nothing created; workloads reference the namespace's `default` ServiceAccount.         |
| `false`  | `my-sa`     | Nothing created; workloads reference `my-sa` (must already exist / be managed elsewhere). |

> **Note:** when `create: false` and no `name` is given, workloads fall back to the namespace's
> built-in `default` ServiceAccount rather than a generated `<release>-<chart>-sa` name. This avoids
> referencing a ServiceAccount that nothing creates (which Kubernetes would reject at pod admission).
> Set `serviceAccount.name` if you want workloads to use a specific pre-existing ServiceAccount.

### Examples

Create the ServiceAccount with a custom name:

```yaml
serviceAccount:
  create: true
  name: platform-sa
```

Use an existing, externally-managed ServiceAccount (chart creates nothing):

```yaml
serviceAccount:
  create: false
  name: my-preexisting-sa
```

Each subchart has its own `serviceAccount` block, so overrides are scoped per component, e.g.:

```yaml
serviceAccount:            # parent (platform) ServiceAccount
  name: platform-sa

studios:
  serviceAccount:          # studios subchart ServiceAccount
    create: false
    name: shared-studios-sa
```

## Migration (breaking change)

Previously, setting `serviceAccount.name` **also suppressed** ServiceAccount creation — it was the
only way to point workloads at an existing ServiceAccount. Creation is now gated solely on
`serviceAccount.create` (default `true`).

If you set `serviceAccount.name` to reference an externally-managed ServiceAccount, add
`serviceAccount.create: false` (in the relevant chart / subchart block) so the chart does not try to
create it and conflict with the existing resource:

```yaml
serviceAccount:
  create: false           # add this line
  name: my-preexisting-sa
```

## Wave build ServiceAccount

When `wave.build.enabled` is `true`, the `wave` subchart creates a second ServiceAccount in the Wave
build namespace (`wave.build.namespace`, `<release namespace>-build` by default). It is the identity of
the build, scan and mirror pods that Wave launches, and it needs no Kubernetes API permissions and no
cloud identity: Wave writes the registry credentials those pods need into the shared build workspace.

It is not controlled by `wave.serviceAccount.*`, which only applies to the ServiceAccount of the Wave
Deployment itself. Use `wave.build.serviceAccountName` (evaluated as a template, `<fullname>-build-sa` by
default) to rename it. The `Role` and `RoleBinding` that let the Wave Deployment's ServiceAccount manage
pods and jobs are created in the same namespace.

## AWS identity of the Wave Deployment in build mode

With `wave.build.enabled`, the Wave Deployment's own ServiceAccount (`<release>-wave-sa` by default)
needs an AWS identity, used to read and write the build logs, locks and scan reports in S3
(`wave.build.s3.bucket`) and to exchange the credentials of `wave.build.registries` for Amazon ECR
tokens. The role needs the permissions of the policy in the
[Enable Wave builds](https://docs.seqera.io/wave/install/aws-build) guide: `ecr:GetAuthorizationToken`,
the ECR push and pull actions on the build and cache repositories (the guide's policy scopes them to
`repository/wave/*`, adapt it if `wave.build.repo` and `wave.build.cache` live elsewhere) and
`s3:GetObject`, `s3:PutObject` and `s3:ListBucket` on the bucket. Provide it in one of two ways:

- **IRSA**: create a role that trusts the cluster's OIDC provider for the ServiceAccount, and annotate
  the ServiceAccount with it:

  ```yaml
  wave:
    serviceAccount:
      annotations:
        eks.amazonaws.com/role-arn: arn:aws:iam::123456789012:role/wave
  ```

- **EKS Pod Identity**: create a role that trusts the `pods.eks.amazonaws.com` service principal
  (`sts:AssumeRole` and `sts:TagSession`), and create a Pod Identity association between the role and
  the Wave ServiceAccount, in the Wave namespace. No annotation is needed, and the chart is not
  changed. It works for the S3 access and for assuming the role of the ECR credentials. When
  `wave.build.registries` uses a role ARN, the trust policy of that role also needs `sts:TagSession` in
  a statement without the external ID condition, because Pod Identity sessions carry tags (creating
  the association with `--disable-session-tags` avoids the tags). When the ECR role is in another AWS
  account, the Wave role also needs `sts:AssumeRole` and `sts:TagSession` on it in its own permissions
  policy; in the same account its trust policy is enough. See `build.registries` in the values and the
  [example](../charts/wave/examples/build/main.tf). The blob cache is the exception, see below.

The build, scan and mirror pods run as the [build ServiceAccount](#wave-build-serviceaccount), which
needs no AWS identity. The blob cache does not use either option: Wave needs static credentials for it
(`wave.blobCache.accessKey` and `wave.blobCache.secretKey`).

## Related settings

- **`serviceAccount.annotations`** — merged with `commonAnnotations` onto the created ServiceAccount.
  Commonly used for cloud IAM binding, e.g. IRSA (`eks.amazonaws.com/role-arn`) or GKE Workload
  Identity (`iam.gke.io/gcp-service-account`). Only applied when the chart creates the ServiceAccount.
- **`serviceAccount.automountServiceAccountToken`** — controls token automounting on the created
  ServiceAccount. Defaults vary by chart: `false` for `platform` and
  `pipeline-optimization`; `true` for `studios`, `mcp`, `wave`, and `agent-backend`.
- **`serviceAccount.imagePullSecretNames`** — extra image pull secrets attached to the ServiceAccount,
  in addition to any generated from `global.imageCredentials` and `global.imageCredentialsSecrets`.
