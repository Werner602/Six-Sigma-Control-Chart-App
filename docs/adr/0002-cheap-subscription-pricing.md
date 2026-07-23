# 0002: Cheap auto-renewable subscription pricing

The app is sold via the App Store with a free tier and a low-priced auto-renewable subscription to unlock the full tool. We deliberately chose a cheap subscription over a one-time purchase or a premium subscription.

## Context

The app is a lightweight utility: on-device control charting with data entry, investigations, and export. It has no server costs. The target users are farm operators, quality leads, and process engineers — people who need a simple tool that works offline and won't push back on a small recurring cost.

The creator's goals are:
1. Long-term recurring revenue without ongoing feature development pressure.
2. High retention (users keep paying because it's too cheap to bother cancelling).
3. Low friction to purchase (no £50+ price tag to justify).

## Decision

Price the full-app subscription low enough that the cost of deciding whether to cancel outweighs the saving. The exact price is TBD, but the principle is: **below the user's "is this worth my time to think about?" threshold**.

Free tier exists to let users validate the app before subscribing. There are no consumables, no credits, no usage caps — just "free with limits" or "paid and unlocked."

## Why cheap subscription over one-time purchase

- **Recurring revenue.** A one-time purchase at a low price (£4.99) captures value once. A cheap subscription (£0.99/month or equivalent) captures value continuously. Over 12 months the user pays roughly the same as a one-time purchase at a typical utility-app price — but the revenue continues beyond year one.
- **Lock-in without resentment.** At a cheap price, the user never feels ripped off. They also never feel motivated to shop for alternatives because the switching cost (finding, learning, migrating) far exceeds the subscription cost. This is the opposite of a premium subscription where users actively evaluate whether they're getting their money's worth.
- **No feature treadmill.** A premium subscription implies ongoing new-value delivery to justify the cost. A cheap subscription decouples revenue from feature output — users pay for *access to the tool they already use*, not for constant updates.

## Why cheap subscription over free-with-ads

- No ads in a professional/industrial tool. Ad-supported would undermine the credibility of a Six Sigma tool.

## Trade-offs

- **App Store cut.** Apple takes 30% (reduces to 15% after year one). Factored into pricing.
- **Perceived value risk.** Very cheap pricing might make the app look unserious. Mitigated by professional chart rendering (Core Graphics), quality UX, and the free tier letting users judge quality before paying.
- **No upgrade path.** A one-time purchase can have a "Pro" IAP ladder; a subscription doesn't ladder as naturally. Mitigated by the free tier acting as the natural "try before you buy."

## Considered Alternatives

- **One-time purchase (£4.99).** Rejected because it's a capped-value sale. Once every user who wants it has bought it, revenue stops. The app becomes a maintenance burden with no income.
- **Premium subscription (£4.99/month).** Rejected because users would expect ongoing feature development to justify the cost, which the creator explicitly doesn't want.

## Status

Accepted
