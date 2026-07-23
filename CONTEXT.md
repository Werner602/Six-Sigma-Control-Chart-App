# Control Chart App

A native iOS application for collecting, importing, and analysing metrics using Six Sigma control charts. Data is stored on-device in DuckDB. Users enter data manually, import CSVs, or paste data into tables. Charts visually flag special causes, which can be investigated and recorded. Geared toward operators, quality leads, and managers — sold as a lightweight commercial tool with a local-only, no-server architecture.

## Pricing

The app uses a free tier + cheap auto-renewable subscription model via App Store IAP. The subscription is priced low enough that switching feels like a hassle, not a saving. The value is in *using* the tool day-to-day, not in continuously receiving new features. Features are progressively unlocked based on tier.

**Free tier**:
- I-MR control chart with basic Western Electric run rules
- Up to 3 metrics
- Basic 5-Why investigation tool
- CSV export
- Unlimited notes on data points

**Paid tier** (cheap auto-renewable subscription):
- Unlimited metrics
- All control chart types (X-bar R, P, U, C, etc.)
- All run rules (full Nelson rules)
- Full DMAIC investigation tools
- PDF export (chart + investigations combined)

## Language

**Metric**:
A measurable attribute the user wants to track and analyse (e.g., milk yield, water pH, daily step count, defect rate). The app is metric-agnostic.
_Avoid_: KPI, measure, parameter

**Data Point**:
A single observation or reading for a metric at a specific time.

**Data Set**:
A collection of data points for a single metric that forms the basis of a control chart analysis.

**Control Chart**:
A Six Sigma statistical chart plotting data points over time with centre line, upper control limit (UCL), and lower control limit (LCL) to distinguish common cause from special cause variation.

**Special Cause**:
A data point or pattern that falls outside control limits or violates a run rule, indicating a non-random event warranting investigation.
_Avoid_: Outlier, anomaly, error

**SPC ID**:
A unique identifier assigned automatically to each flagged special cause (e.g., SPC001, SPC002), used for tracking, filtering, and cross-referencing in reports.

**5-Why Analysis** (free tier):
A lightweight root cause investigation tool that iteratively asks "why" five times to drill down to the root cause of a special cause.

**DMAIC Investigation** (paid tier):
A full Define-Measure-Analyze-Improve-Control framework attached to a special cause, replacing the basic 5-Why for paid users.

**Note**:
A free-text observation attached to any data point (not only special causes). User can add notes at any time.

**Report**:
An export of a metric's data set, control chart, and associated investigations, generated for sharing or record-keeping.
