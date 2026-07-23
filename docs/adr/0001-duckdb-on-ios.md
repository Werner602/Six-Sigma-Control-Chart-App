# 0001: Local-only DuckDB on iOS

We are building a standalone iOS control chart app with zero server infrastructure. All data lives on-device. We chose DuckDB over SQLite for the embedded database.

## Context

The app stores metrics, data points, special cause investigations, and user notes. The most performance-sensitive operation is generating an I-MR control chart: computing running mean, moving range, upper/lower control limits (3σ), and run-rule violations across potentially thousands of data points per metric.

Post-launch, we will add more chart types (X-bar R, P, U, C) and the full Nelson run-rule set — all of which lean heavily on window functions and statistical aggregates.

## Decision

Use DuckDB embedded on iOS via its Swift package as the on-device database.

## Why DuckDB over SQLite

- **Window functions as a first-class feature.** Control charts need running averages, moving ranges, and lagged comparisons. DuckDB's columnar engine and SQL window support make these queries fast and expressible in pure SQL rather than needing app-layer computation.
- **Native CSV/Parquet import.** Users can paste data or import CSVs — DuckDB reads these directly without manual parsing in Swift.
- **Analytical query performance.** Columnar storage means computing UCL/LCL across a full data set is significantly faster than row-based SQLite for this workload.
- **SQLite would work**, but every control chart query would require the app to fetch raw rows and compute statistics in Swift. DuckDB pushes that work into the database engine where it belongs.

## Trade-offs

- **Binary size.** DuckDB adds ~20MB to the app bundle vs ~1MB for SQLite. Acceptable for a utility app.
- **Ecosystem maturity.** SQLite is more battle-tested on iOS. DuckDB's iOS support is newer but well-maintained. Core operations (INSERT, SELECT, window functions) are the same stable codebase as the server-side DuckDB.
- **Write performance.** Row-by-row inserts are slower than SQLite. Mitigated by batching data point imports and limiting manual entry to one point at a time.

## Considered Alternatives

- **SQLite + Swift computation.** Rejected because it moves analytical logic out of the database — every chart render would fetch all rows and recompute stats in app code. More code, more bugs, slower for large data sets.

## Status

Accepted
