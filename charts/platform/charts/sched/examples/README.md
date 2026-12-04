# sched Examples

## standalone.yaml

Minimal values for deploying the `sched` chart independently, without the parent `platform` chart.

Platform must already be running with RS256 token signing enabled
(`TOWER_AUTH_TOKEN_SIGNING_RS256_ENABLED=true`), the `sched` Micronaut environment and
`SCHED_SERVER_URL` set to `https://<schedDomain>`. The parent `platform` chart sets all three when
`sched.enabled` is true.

### Ingress configuration

The example omits ingress details because the right configuration depends on your ingress
controller and cloud provider. See the
[ingress configurations guide](../../../examples/ingress-configurations/README.md)
for ready-to-use examples covering NGINX + cert-manager, AWS ALB, GKE managed certificates,
Traefik, wildcard TLS, and more.
