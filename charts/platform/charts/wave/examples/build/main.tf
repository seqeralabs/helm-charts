# Wave build features on AWS: the infrastructure the `wave` chart expects when `build.enabled` is true.
#
# It creates:
# - an EFS file system with an access point (POSIX user 101:101, the user Wave runs as), for the
#   build workspace shared by the Wave pod and the build pods
# - the ECR repositories for the built images and the BuildKit cache
# - the S3 bucket for the build logs and lock files
# - the IAM role of the Wave pod (EKS Pod Identity) and the IAM role Wave assumes to get ECR tokens
# - optionally, a managed node group for the build pods
#
# It does not create the EKS cluster, the PostgreSQL database or Redis. The cluster needs the
# "EKS Pod Identity Agent" and "AWS EFS CSI Driver" add-ons.
#
# Usage:
#   terraform init
#   terraform apply -var region=eu-west-2 -var cluster_name=my-cluster \
#     -var 'subnet_ids=["subnet-aaaa", "subnet-bbbb"]'
#
# See README.md for the next steps and wave-build.yaml for the matching Helm values.

terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.80"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.5"
    }
  }
}

variable "region" {
  description = "AWS region of the EKS cluster"
  type        = string
}

variable "cluster_name" {
  description = "Name of the EKS cluster where Wave runs"
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets for the EFS mount targets and the build nodes: one subnet per availability zone, EFS allows a single mount target per zone"
  type        = list(string)
}

variable "name" {
  description = "Prefix of the names of the resources, and the first part of the ECR repository names"
  type        = string
  default     = "wave"
}

variable "namespace" {
  description = "Kubernetes namespace of the Wave release"
  type        = string
  default     = "wave"
}

variable "service_account_name" {
  description = "ServiceAccount of the Wave pod (serviceAccount.name in the Helm values)"
  type        = string
  default     = "wave-sa"
}

variable "build_node_role_arn" {
  description = "IAM role of the nodes, to create the build node group. Leave empty to use a node group you already have"
  type        = string
  default     = ""
}

variable "build_node_instance_types" {
  description = "Instance types of the build node group"
  type        = list(string)
  default     = ["m6i.xlarge"]
}

provider "aws" {
  region = var.region
}

data "aws_caller_identity" "current" {}

data "aws_eks_cluster" "this" {
  name = var.cluster_name
}

locals {
  account_id = data.aws_caller_identity.current.account_id
  registry   = "${local.account_id}.dkr.ecr.${var.region}.amazonaws.com"
  ecr_arn    = "arn:aws:ecr:${var.region}:${local.account_id}:repository/${var.name}/*"
}

# ---------------------------------------------------------------------------------------------
# EFS: the build workspace
# ---------------------------------------------------------------------------------------------

resource "aws_security_group" "efs" {
  name_prefix = "${var.name}-efs-"
  description = "NFS access to the Wave build workspace"
  vpc_id      = data.aws_eks_cluster.this.vpc_config[0].vpc_id

  ingress {
    description     = "NFS from the EKS nodes"
    from_port       = 2049
    to_port         = 2049
    protocol        = "tcp"
    security_groups = [data.aws_eks_cluster.this.vpc_config[0].cluster_security_group_id]
  }
}

resource "aws_efs_file_system" "wave" {
  encrypted = true

  tags = {
    Name = var.name
  }
}

resource "aws_efs_mount_target" "wave" {
  for_each = toset(var.subnet_ids)

  file_system_id  = aws_efs_file_system.wave.id
  subnet_id       = each.value
  security_groups = [aws_security_group.efs.id]
}

# The root of an EFS file system is owned by root and Wave runs as UID 101: the access point makes
# every client of the volume act as that user, and creates its root directory with that owner.
resource "aws_efs_access_point" "wave" {
  file_system_id = aws_efs_file_system.wave.id

  posix_user {
    uid = 101
    gid = 101
  }

  root_directory {
    path = "/wave"

    creation_info {
      owner_uid   = 101
      owner_gid   = 101
      permissions = "755"
    }
  }

  depends_on = [aws_efs_mount_target.wave]
}

# ---------------------------------------------------------------------------------------------
# ECR and S3
# ---------------------------------------------------------------------------------------------

# Amazon ECR does not create repositories on push, and Wave mirrors an image to
# <build.repo prefix>/<image path>: create one repository per mirrored image as well, for example
# "${var.name}/mirror/library/alpine".
resource "aws_ecr_repository" "wave" {
  for_each = toset(["build", "cache"])

  name = "${var.name}/${each.value}"
}

resource "aws_s3_bucket" "wave" {
  bucket = "${var.name}-${local.account_id}-${var.region}"
}

resource "aws_s3_bucket_public_access_block" "wave" {
  bucket = aws_s3_bucket.wave.id

  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

# ---------------------------------------------------------------------------------------------
# IAM
# ---------------------------------------------------------------------------------------------

data "aws_iam_policy_document" "ecr" {
  statement {
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:CompleteLayerUpload",
      "ecr:DescribeImages",
      "ecr:DescribeRepositories",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
    ]
    resources = [local.ecr_arn]
  }
}

# The role of the Wave pod, associated with its ServiceAccount through EKS Pod Identity
data "aws_iam_policy_document" "wave_trust" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]

    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "wave" {
  name               = var.name
  assume_role_policy = data.aws_iam_policy_document.wave_trust.json
}

# Wave does not authenticate to ECR with its own identity: it assumes the role below, with the
# external ID, to get an ECR token. Pod Identity sessions carry tags, so the role also needs
# sts:TagSession, in a statement without the external ID condition.
data "aws_iam_policy_document" "wave" {
  statement {
    actions   = ["s3:ListBucket", "s3:ListBucketMultipartUploads"]
    resources = [aws_s3_bucket.wave.arn]
  }

  statement {
    actions = [
      "s3:AbortMultipartUpload",
      "s3:DeleteObject",
      "s3:GetObject",
      "s3:ListMultipartUploadParts",
      "s3:PutObject",
    ]
    resources = ["${aws_s3_bucket.wave.arn}/*"]
  }

  statement {
    actions   = ["sts:AssumeRole", "sts:TagSession"]
    resources = [aws_iam_role.ecr.arn]
  }
}

resource "aws_iam_role_policy" "wave" {
  name   = "s3-and-assume-ecr"
  role   = aws_iam_role.wave.id
  policy = data.aws_iam_policy_document.wave.json
}

resource "aws_iam_role_policy" "wave_ecr" {
  name   = "ecr"
  role   = aws_iam_role.wave.id
  policy = data.aws_iam_policy_document.ecr.json
}

resource "aws_eks_pod_identity_association" "wave" {
  cluster_name    = var.cluster_name
  namespace       = var.namespace
  service_account = var.service_account_name
  role_arn        = aws_iam_role.wave.arn
}

# The role Wave assumes to push to, and pull from, the ECR repositories
resource "random_password" "ecr_external_id" {
  length  = 32
  special = false
}

data "aws_iam_policy_document" "ecr_trust" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = [aws_iam_role.wave.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "sts:ExternalId"
      values   = [random_password.ecr_external_id.result]
    }
  }

  statement {
    actions = ["sts:TagSession"]

    principals {
      type        = "AWS"
      identifiers = [aws_iam_role.wave.arn]
    }
  }
}

resource "aws_iam_role" "ecr" {
  name               = "${var.name}-ecr"
  assume_role_policy = data.aws_iam_policy_document.ecr_trust.json
}

resource "aws_iam_role_policy" "ecr" {
  name   = "ecr"
  role   = aws_iam_role.ecr.id
  policy = data.aws_iam_policy_document.ecr.json
}

# ---------------------------------------------------------------------------------------------
# Build nodes (optional)
# ---------------------------------------------------------------------------------------------

# The build, scan and mirror pods run on nodes labeled like the build.nodeSelector values of the
# chart (service=wave-build by default). Skip this resource to use an existing node group with
# that label.
resource "aws_eks_node_group" "build" {
  count = var.build_node_role_arn == "" ? 0 : 1

  cluster_name    = var.cluster_name
  node_group_name = "${var.name}-build"
  node_role_arn   = var.build_node_role_arn
  subnet_ids      = var.subnet_ids
  instance_types  = var.build_node_instance_types

  labels = {
    service = "wave-build"
  }

  scaling_config {
    min_size     = 1
    max_size     = 3
    desired_size = 1
  }

  lifecycle {
    ignore_changes = [scaling_config[0].desired_size]
  }
}

# ---------------------------------------------------------------------------------------------
# Outputs: the values of wave-build.yaml
# ---------------------------------------------------------------------------------------------

output "efs_id" {
  description = "build.awsEfsId"
  value       = aws_efs_file_system.wave.id
}

output "efs_access_point_id" {
  description = "build.awsEfsAccessPointId"
  value       = aws_efs_access_point.wave.id
}

output "build_repo" {
  description = "build.repo"
  value       = aws_ecr_repository.wave["build"].repository_url
}

output "cache_repo" {
  description = "build.cache"
  value       = aws_ecr_repository.wave["cache"].repository_url
}

output "s3_bucket" {
  description = "build.s3.bucket"
  value       = aws_s3_bucket.wave.bucket
}

output "registry" {
  description = "Key of build.registries"
  value       = local.registry
}

output "ecr_role_arn" {
  description = "Username of the registry credentials Secret"
  value       = aws_iam_role.ecr.arn
}

output "ecr_external_id" {
  description = "Password of the registry credentials Secret"
  value       = random_password.ecr_external_id.result
  sensitive   = true
}
