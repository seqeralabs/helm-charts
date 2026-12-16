# wave Examples

## build/

A longer example of a Wave installation with the build features on AWS: a Terraform file for the
infrastructure (EFS, ECR, S3, IAM and the EKS Pod Identity association) and the matching Helm
values. See [build/README.md](build/README.md).

## standalone.yaml

Minimal values for deploying the `wave` chart independently, without the parent `platform` chart.

### Ingress configuration

The example omits ingress details because the right configuration depends on your ingress
controller and cloud provider. See the
[ingress configurations guide](../../../examples/ingress-configurations/README.md)
for ready-to-use examples covering NGINX + cert-manager, AWS ALB, GKE managed certificates,
Traefik, wildcard TLS, and more.
