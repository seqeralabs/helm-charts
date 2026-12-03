# Changelog

All notable changes to this chart will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-11-27

### Added

- Initial release of the `consumption-service` chart, deploying the Seqera consumption service
  (`appVersion` `v1.0.1`) against an external PostgreSQL database. A `migrate-db` init container
  applies the database migrations and creates the schema at `database.schema` before the service
  starts. It gets the same `extraEnvVars`, `extraEnvVarsCMs` and `extraEnvVarsSecrets` as the
  service, so a database override migrates where the service runs. `database.schema` can't be
  `public`, where the service refuses to start.
- The service verifies Platform's tokens against Platform's JWKS endpoint (`platform.jwksUrl`)
  and accepts only Platform's issuer (`platform.issuers`), both derived from the `global` values
  by default.
- Metronome billing is not configured. Usage is still recorded and budgets work, but the metering
  service still tries Metronome: each Seqera AI usage record logs an error for the organization's
  missing Metronome customer, and the call still succeeds.
