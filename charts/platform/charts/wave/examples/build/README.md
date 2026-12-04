# Wave build installation on AWS

This example installs Wave with the build features (on-demand container builds and freeze) on Amazon
EKS. It has two parts:

- [`main.tf`](main.tf): the AWS infrastructure, with Terraform.
- [`wave-build.yaml`](wave-build.yaml): the matching Helm values for the `wave` chart.

The Seqera documentation describes the same setup step by step:
[Enable Wave builds](https://docs.seqera.io/wave/install/aws-build).

## What gets created

| Resource                         | Used for                                                                              |
| -------------------------------- | ------------------------------------------------------------------------------------- |
| EFS file system and access point | The build workspace shared by the Wave pod and the build pods (`build.awsEfsId`)      |
| ECR repositories `build`, `cache` | The built images and the BuildKit layer cache (`build.repo`, `build.cache`)           |
| S3 bucket                        | The build logs and lock files (`build.s3.bucket`)                                     |
| IAM role of the Wave pod         | S3 access and the permission to assume the ECR role, through EKS Pod Identity         |
| IAM role of ECR                  | Assumed by Wave, with an external ID, to push to and pull from the repositories      |
| Node group (optional)            | The nodes labeled `service=wave-build` that run the build pods                        |

The EFS access point matters: the root of an EFS file system is owned by root and Wave runs as UID
101, so without it builds fail with `Permission denied`. The access point makes every client of the
volume, build pods included, act as UID and GID 101.

## Prerequisites

- An EKS cluster with the **EKS Pod Identity Agent** and **AWS EFS CSI Driver** add-ons.
- A PostgreSQL database and a Redis for Wave, as in [`standalone.yaml`](../standalone.yaml).
- Private subnets of the cluster, one per availability zone, for the EFS mount targets.

## Steps

1. Create the infrastructure:

   ```bash
   terraform init
   terraform apply \
     -var region=eu-west-2 \
     -var cluster_name=my-cluster \
     -var 'subnet_ids=["subnet-aaaa", "subnet-bbbb"]'
   ```

   `namespace` and `service_account_name` (`wave` and `wave-sa` by default) must match the
   namespace of the Helm release and `serviceAccount.name` in the values.

2. Create the namespace and the Secrets. The registry credentials are the ECR role and its external
   ID, both Terraform outputs:

   ```bash
   kubectl create namespace wave

   kubectl -n wave create secret generic wave-ecr-registry \
     --from-literal=username="$(terraform output -raw ecr_role_arn)" \
     --from-literal=password="$(terraform output -raw ecr_external_id)"
   ```

   Create `wave-db-credentials` and `wave-redis-credentials` like in `standalone.yaml`.

3. Copy the outputs of `terraform output` into `wave-build.yaml` (each placeholder names its output),
   then install the chart:

   ```bash
   helm upgrade --install wave seqera/wave -f wave-build.yaml -n wave
   ```

   The chart creates the build namespace (`wave-build`), the build `ServiceAccount`, `Role` and
   `RoleBinding`, and the volume and claim of the workspace in both namespaces.

4. Check that builds work (replace the host with `global.waveDomain`):

   ```bash
   curl -s -X POST https://wave.example.com/v1alpha2/container \
     -H 'Content-Type: application/json' \
     -d '{"packages":{"type":"CONDA","entries":["jq"],"channels":["conda-forge"]},"containerPlatform":"linux/amd64"}'
   ```

   The response has a `buildId`: `GET /v1alpha1/builds/<buildId>/status` reports `COMPLETED` once the
   image is in the `build` repository.

## Good to know

- **Registry credentials.** Wave needs credentials for every registry it pushes to or pulls from.
  For ECR they are the role to assume and its external ID, as above: the role's trust policy must
  allow the Wave role `sts:AssumeRole` (with the external ID) and, in a separate statement without
  the external ID condition, `sts:TagSession`, which EKS Pod Identity sessions require.
- **Mirroring** (`mirror.enabled`) needs a Seqera Platform paired with this Wave, and a Platform
  access token in the request. A mirrored image goes to `<build.repo prefix>/<image path>`, for
  example `wave/mirror/library/alpine`: ECR does not create repositories on push, so create one
  repository per mirrored image.
- **Changing the access point** of an existing installation: scale Wave down, delete the chart's
  `PersistentVolumeClaim`s and `PersistentVolume`s (the data is kept), then upgrade.
- **Uninstalling the release** also deletes the build namespace, which the chart creates, and
  everything in it.
- **Clean up** with `terraform destroy`. Delete the ECR repositories you created for mirrored images
  first.
