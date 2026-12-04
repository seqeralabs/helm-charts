# Changelog

All notable changes to this chart will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-11-27

### Added

- Initial release of the `consumption-service` chart, deploying the Seqera consumption service
  (`appVersion` `v1.1.0`) against an external MySQL 8.0.24+ or MariaDB 10.11+ database, as Seqera
  Platform supports. `database.dialect` (`mysql` or `mariadb`) picks the JDBC URL scheme and the
  Micronaut environment. The database at `database.name` must exist beforehand, separate from
  Platform's; it is also the schema the service qualifies its SQL with. A wait-for-MySQL init
  container, then a `migrate-db` init container, which applies the database migrations, run
  before the service starts. `migrate-db` gets the same `extraEnvVars`, `extraEnvVarsCMs` and
  `extraEnvVarsSecrets` as the service, so a database override migrates where the service runs.
  `database.connectionOptions` adds options to the JDBC URL, such as TLS settings.
- The service verifies Platform's tokens against Platform's JWKS endpoint (`platform.jwksUrl`)
  and accepts only Platform's issuer (`platform.issuers`), both derived from the `global` values
  by default.
- Metronome billing is not configured. Usage is still recorded and budgets work, but the metering
  service still tries Metronome: each Seqera AI usage record logs an error for the organization's
  missing Metronome customer, and the call still succeeds.
