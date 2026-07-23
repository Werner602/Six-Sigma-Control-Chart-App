# Control Chart App — Specification

## Problem Statement

Farm operators, quality leads, and process engineers need a simple, mobile way to track metrics and monitor process stability using Six Sigma control charts. Existing tools are either expensive desktop statistical packages (Minitab, JMP), complex ERP modules, or generic spreadsheet charting that doesn't understand control limits or run rules. There is no lightweight, affordable mobile app that lets a user walk a farm or plant floor, log a data point, and instantly see whether the process is in control.

Users need a tool that:
- Works offline, on-device, with zero infrastructure
- Lets them enter data in seconds as they move through their operation
- Automatically computes control limits and flags special causes
- Records investigations into those special causes
- Exports a report when they need one
- Costs little enough that switching to a competitor is never worth the hassle

## Solution

A native iOS app (Swift/SwiftUI, iOS 16+) with an embedded DuckDB database. The user creates metrics, enters or imports data points, and the app renders real I-MR control charts using Core Graphics. Special causes are flagged automatically via Western Electric run rules and assigned unique SPC IDs. Each SPC can be investigated with a 5-Why or DMAIC tool (depending on tier). Notes can be attached to any data point. Data can be exported as CSV or as a full PDF report including the chart and investigations.

The app is free for up to 3 metrics with basic I-MR charts and 5-Why investigations. A cheap auto-renewable subscription unlocks unlimited metrics, all control chart types, full Nelson run rules, DMAIC investigations, and PDF export.

## User Stories

### Metrics & Data Entry

1. As a user, I want to create a new metric by giving it a name and choosing a unit of measure, so that I can start tracking something I care about.
2. As a user, I want to see a list of all my metrics on the home screen, so that I can quickly navigate to the one I want to update.
3. As a user, I want to tap a metric and enter a single data point (value + optional timestamp), so that I can log an observation in under 5 seconds while on the move.
4. As a user, I want the data point entry to auto-fill the current timestamp, so that I don't have to tap through date pickers for every entry.
5. As a user, I want to import a CSV file to bulk-load data points for a metric, so that I can get historical data into the app without manual entry.
6. As a user, I want to paste tabular data (from a spreadsheet, notes app, etc.) directly into a table that populates the data set, so that I can quickly load data without going through a file picker.
7. As a user, I want to edit or delete an individual data point, so that I can correct entry mistakes.
8. As a user, I want to see a raw data table view for any metric, so that I can scroll through and verify all observations.
9. As a user, I want to see how many data points I've logged for each metric on the home screen, so that I know which metrics have enough data for a meaningful chart.

### Control Charts

10. As a user, I want to see an I-MR control chart for any metric with at least 2 data points, so that I can visually assess process stability.
11. As a user, I want the control chart to display the centre line (mean), upper control limit (UCL at +3σ), and lower control limit (LCL at −3σ) as distinct styled lines, so that I can immediately see where the boundaries are.
12. As a user, I want the chart to show a moving range (MR) chart below the individuals chart, so that I can assess variation separately from the mean.
13. As a user, I want the chart to update automatically when I add a new data point, so that I get immediate visual feedback.
14. As a user, I want to tap on any data point on the chart to see its value, date, and any attached notes, so that I can inspect individual observations.
15. As a user, I want to pinch/zoom and scroll the chart horizontally, so that I can examine dense data sets.
16. As a paid user, I want the app to suggest the best control chart type for my data (I-MR, X-bar R, P, U, C) when I create a new metric, so that I don't need to be a Six Sigma expert to choose correctly.
17. As a paid user, I want to switch between available chart types for any metric, so that I can analyse the same data through different lenses.

### Special Cause Detection

18. As a user, I want the chart to automatically flag data points that violate Western Electric run rules, so that I know immediately when something unusual is happening.
19. As a user, I want each flagged special cause to receive a unique SPC ID (e.g., SPC001), so that I can track and reference it across the app.
20. As a user, I want flagged data points to be visually distinct on the chart (colour, marke shape, annotation), so that special causes are obvious at a glance.
21. As a user, I want to see the specific rule that was violated when I tap a flagged point, so that I know *why* it was flagged.
22. As a user, I want a filter to show only metrics with unresolved special causes, so that I can quickly triage what needs attention.
23. As a paid user, I want the app to apply the full set of Nelson run rules for detection, so that I have comprehensive pattern detection.

### Investigations

24. As a free user, I want to start a 5-Why investigation on any flagged special cause by tapping it on the chart, so that I can begin root cause analysis immediately.
25. As a free user, I want the 5-Why tool to guide me through five successive "why" questions, capturing my answers at each level, so that I follow a structured investigation.
26. As a free user, I want an investigation to be marked as "incomplete" until all five whys and a corrective action are filled, so that I don't forget to finish it.
27. As a paid user, I want to use a full DMAIC investigation framework instead of the basic 5-Why, with structured fields for each phase (Define, Measure, Analyze, Improve, Control), so that I can run more rigorous investigations.
28. As a user, I want to see a list of all special causes for a metric, with their SPC IDs and investigation status (complete/incomplete), so that I can review what's been addressed.
29. As a user, I want to add free-text notes to any data point at any time, regardless of whether it's flagged as a special cause, so that I can record observations in context.
30. As a user, I want to scroll through all special causes and their investigations grouped by metric, so that I can do a periodic review across my operation.

### Reports & Export

31. As a free user, I want to export a metric's raw data as a CSV file, so that I can use it in other tools.
32. As a paid user, I want to export a PDF report containing the control chart, data table, and all investigations for a metric, so that I have a professional document for meetings or records.
33. As a user, I want the PDF to include the date range, metric name, chart, and investigation summaries, so that the report is self-contained.

### Subscription & Onboarding

34. As a new user, I want to try the full app for a limited period (e.g., 14-day free trial), so that I can evaluate before subscribing.
35. As a user, I want to see a clear indicator of which features are locked behind the subscription and which are free, so that I'm never confused about what I can do.
36. As a user, I want to subscribe from within the app via a standard App Store purchase sheet, so that the flow is familiar and trusted.
37. As a subscriber, I want my subscription to restore automatically on any device signed into my Apple ID, so that I don't lose access when I get a new phone.

### General

38. As a user, I want all my data to stay on-device with no server communication, so that I never worry about privacy or connectivity.
39. As a user, I want the app to work fully offline at all times, so that I can use it in the field without internet access.
40. As a user, I want the app to feel fast and responsive even with thousands of data points, so that I never wait for charts to render.

## Implementation Decisions

### Architecture

- **iOS native, Swift/SwiftUI, iOS 16+.** No cross-platform framework. SwiftUI for all views, UIKit interop only if unavoidable.
- **DuckDB embedded on-device.** All data stored locally. No network calls, no server, no cloud sync. DuckDB handles both storage and analytical queries (window functions for control chart computation).
- **Local-only, zero-server architecture.** The app is self-contained. The only external integration is App Store IAP for subscription management.
- **Core Graphics for control chart rendering.** Not Swift Charts. The chart is drawn programmatically to achieve precise control over control limit lines, zone shading, run rule markers, and SPC annotations.
- **Payments via StoreKit 2 (App Store IAP).** Auto-renewable subscription for the paid tier. No Stripe or external payment processor.

### Data Model (DuckDB Schema)

Four core tables:

- **metrics** — id (UUID), name (text), unit (text), chart_type (text, default "imr"), created_at (timestamp)
- **data_points** — id (UUID), metric_id (FK), value (double), timestamp (datetime), created_at (timestamp)
- **special_causes** — id (UUID), spc_id (text, e.g. "SPC001"), metric_id (FK), data_point_id (FK), run_rule_violated (text), investigation_status (text: "open" / "closed"), created_at (timestamp)
- **investigations** — id (UUID), special_cause_id (FK), tier (text: "5-why" / "dmaic"), content (JSON — structured fields depending on tier), is_complete (boolean), created_at, updated_at
- **notes** — id (UUID), data_point_id (FK), text (text), created_at (timestamp)

### Control Chart Engine

A set of pure Swift functions (no DuckDB dependency) that compute the I-MR chart from a sorted array of data point values:

- **Compute control limits**: mean, moving range, average moving range, D3/D4 constants for UCL/LCL
- **Evaluate run rules**: apply selected Western Electric or Nelson rules, return a list of flagged indices with the violated rule
- **Generate chart model**: struct containing centre line values, UCL/LCL arrays, flagged points, and data point display models

This engine is tested as the primary seam with no dependencies.

### Run Rules (v1: 4 basic Western Electric rules)

1. Any point beyond ±3σ (UCL/LCL)
2. 2 of 3 consecutive points beyond ±2σ on the same side of centre
3. 4 of 5 consecutive points beyond ±1σ on the same side of centre
4. 8 consecutive points on the same side of centre

These are implemented as composable rule evaluators — each rule is a struct conforming to a `RunRule` protocol. Adding the full Nelson set later means implementing 4 more structs.

### Chart Auto-Suggestion (paid tier)

When a user creates a metric, the app analyses the data type (continuous measurement vs attribute/count) and data characteristics (subgroups available? constant sample size?) to suggest the appropriate chart type. Implemented as a heuristic function, not ML.

### Investigation Content (JSON structure)

**5-Why** (free):
```json
{
  "problem_statement": "...",
  "whys": ["Why 1", "Why 2", "...", "Why 5"],
  "root_cause": "...",
  "corrective_actions": ["Action 1", "Action 2"]
}
```

**DMAIC** (paid):
```json
{
  "define": { "problem": "...", "goal": "...", "scope": "..." },
  "measure": { "baseline": "...", "data_collection": "..." },
  "analyze": { "root_cause": "...", "tools_used": "..." },
  "improve": { "solutions": ["..."], "implementation_plan": "..." },
  "control": { "monitoring_plan": "...", "response_plan": "..." }
}
```

### Data Import

- **CSV import** via `UIDocumentPickerViewController` → DuckDB-native CSV reader → validate columns → insert into data_points
- **Paste from clipboard** → parse tab/ comma-separated values → same validation pipeline
- Validation: numeric values, parseable timestamps, no duplicate timestamps for the same metric (configurable)

### Report Generation

- **CSV export**: query data_points for metric, write to temp file, present share sheet
- **PDF export**: render chart to PDF via Core Graphics PDF context, combine with data table text and investigation summaries using PDFKit. Full landscape layout.

### Subscription & Entitlements

- Free tier vs paid tier gated through `StoreKit 2` `Product.SubscriptionInfo`
- Feature flags driven by `isPaidUser` computed from StoreKit receipt status
- On-device only — no receipt server validation. Accept the risk of jailbroken receipts for v1 simplicity.
- 14-day free trial offered via App Store introductory offer

## Testing Decisions

### Philosophy

Test external behaviour, not implementation details. Focus on the computations and rules that define correctness — chart math, run rule detection, investigation logic. Don't write tests that assert which DuckDB methods were called or which view appeared; write tests that assert the right SPCs were flagged for a given data set.

### Seams (in priority order)

1. **Control Chart Engine** (highest seam)
   - Pure computation: array of values → `ControlChartOutput` with centre line, UCL, LCL, moving range
   - Test: known data sets produce known control limits. E.g., 25 data points with known mean 10 and σ 2 should have UCL = 16, LCL = 4.
   - Test: constant-value data set produces zero moving range and undefined control limits (handled gracefully).
   - Test: data set with a known outlier produces expected UCL/LCL shift on recompute.

2. **Run Rule Evaluator**
   - Pure computation: chart output + data points → list of `SpecialCauseFlag` structs
   - Test: a point beyond ±3σ is flagged with the correct rule.
   - Test: 8 consecutive points on one side are flagged.
   - Test: 2 of 3 beyond 2σ are flagged; 2 of 3 where one is within 2σ are not.
   - Test: empty data set produces no flags.
   - Test: all four v1 rules fire independently and don't mask each other.

3. **DuckDB Data Store**
   - Integration tests against an in-memory DuckDB instance
   - Test: CRUD cycles for metrics, data points, investigations, notes
   - Test: query for control chart data returns sorted, correctly typed rows
   - Test: CSV import pipeline produces correct row count
   - Test: cascade delete behaviour when a metric is removed

### What is NOT tested in automation

- SwiftUI view layout and navigation (manual QA / screenshot tests later)
- Core Graphics chart rendering (visual QA — pixel-perfect chart rendering is a design concern, not a correctness concern)
- Share sheet export flow (manual QA)
- IAP subscription flow (sandbox testing via App Store Connect)

### Prior Art

No existing tests in this project (greenfield). The above seam choices mirror the approach in well-structured Swift apps where business logic is factored out of views into pure model functions.

## Out of Scope

- **Cross-platform (Android).** iOS-only for v1. Revisit if demand justifies.
- **Cloud sync or multi-device.** Local-only architecture is intentional. Cloud sync or backup would require a server and a fundamentally different architecture.
- **Real-time sensor integration (Bluetooth, IoT).** Manual data entry and CSV import only for v1.
- **ML-based anomaly detection.** Rule-based run rules only. ML would require training data, a model, and on-device inference — out of scope.
- **User accounts or sign-in.** No accounts. The only identity is the Apple ID used for the subscription.
- **Web dashboard or companion app.** App-only. No API, no web frontend.
- **Localization.** English-only for v1.
- **Dark mode / theming.** System light/dark mode via SwiftUI defaults. No custom theming.
- **Accessibility (VoiceOver, Dynamic Type).** Required for App Store compliance but excluded from v1 spec; addressed via standard SwiftUI controls in implementation.
- **iPad or Mac Catalyst.** iPhone-first. iPad compatibility via SwiftUI layout adaptation if natural; no dedicated iPad or Mac Catalyst work.

## Further Notes

- The subscription pricing is deliberately cheap (under £1/month or equivalent) to create switching-cost lock-in. See ADR-0002 for the full rationale.
- DuckDB vs SQLite decision is documented in ADR-0001.
- The app name and icon are yet to be decided — "Control Chart App" is a working title.
- The metric limit on the free tier (3 metrics) is enough for a user to validate the app with real data before subscribing. No time-based trial is planned — the free tier is permanent.
- All chart computations use the standard Montgomery / ASTM constants for control limit calculation (A2, D3, D4, E2). These are hardcoded in the Control Chart Engine.
