# Changelog

All notable changes to this chart will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-12-02

### Added

- First release of the `sched` chart, which deploys Seqera Intelligent Compute's scheduler. It is
  usually deployed through the parent `platform` chart with `sched.enabled`.
- `metrics.enabled` (off by default) serves `/prometheus` and `/metrics`, which sched answers
  without authentication.
