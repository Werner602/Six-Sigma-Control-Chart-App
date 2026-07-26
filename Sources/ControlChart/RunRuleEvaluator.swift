import Foundation

public struct SpecialCauseFlag: Equatable, Identifiable {
    public let spcID: String
    public let dataPointIndex: Int
    public let value: Double
    public let rule: String
    public var id: String { spcID }

    public init(spcID: String, dataPointIndex: Int, value: Double, rule: String) {
        self.spcID = spcID
        self.dataPointIndex = dataPointIndex
        self.value = value
        self.rule = rule
    }
}

private var _spcCounter: Int = 0

private func nextSPCID() -> String {
    _spcCounter += 1
    return String(format: "SPC%03d", _spcCounter)
}

private func isNotAlreadyFlagged(_ flags: [SpecialCauseFlag], index: Int, rulePrefix: String) -> Bool {
    !flags.contains { $0.dataPointIndex == index && $0.rule.hasPrefix(rulePrefix) }
}

public var spcCounter: Int { _spcCounter }

public enum RunRuleEvaluator {

    /// Evaluate Western Electric rules (free tier).
    public static func evaluate(result: IMRResult) -> [SpecialCauseFlag] {
        evaluate(result: result, includeNelson: false)
    }

    /// Evaluate with option to include full Nelson set (paid tier).
    public static func evaluate(result: IMRResult, includeNelson: Bool) -> [SpecialCauseFlag] {
        _spcCounter = 0
        var flags: [SpecialCauseFlag] = []

        let sigma = result.estimatedSigma
        let zoneAPlus = result.centreLine + 2 * sigma
        let zoneAMinus = result.centreLine - 2 * sigma
        let zoneBPlus = result.centreLine + sigma
        let zoneBMinus = result.centreLine - sigma

        let beyondPlus2s = result.values.map { $0 >= zoneAPlus }
        let beyondMinus2s = result.values.map { $0 <= zoneAMinus }
        let beyondPlus1s = result.values.map { $0 > zoneBPlus }
        let beyondMinus1s = result.values.map { $0 < zoneBMinus }
        let aboveCL = result.values.map { $0 > result.centreLine }
        let belowCL = result.values.map { $0 < result.centreLine }

        // Rule 1: Any point beyond ±3σ (UCL/LCL)
        for (index, value) in result.values.enumerated() {
            if value > result.ucl || value < result.lcl {
                flags.append(SpecialCauseFlag(
                    spcID: nextSPCID(),
                    dataPointIndex: index,
                    value: value,
                    rule: "Rule 1 — Point beyond control limit"
                ))
            }
        }

        // Rule 2: 2 of 3 consecutive points beyond ±2σ on same side
        if result.values.count >= 3 {
            for i in 0..<(result.values.count - 2) {
                let windowAbove = [beyondPlus2s[i], beyondPlus2s[i+1], beyondPlus2s[i+2]]
                if windowAbove.filter({ $0 }).count >= 2 {
                    for offset in 0..<3 where beyondPlus2s[i + offset] {
                        let idx = i + offset
                        if isNotAlreadyFlagged(flags, index: idx, rulePrefix: "Rule 2") {
                            flags.append(SpecialCauseFlag(
                                spcID: nextSPCID(),
                                dataPointIndex: idx,
                                value: result.values[idx],
                                rule: "Rule 2 — 2 of 3 consecutive points beyond +2σ"
                            ))
                        }
                    }
                }

                let windowBelow = [beyondMinus2s[i], beyondMinus2s[i+1], beyondMinus2s[i+2]]
                if windowBelow.filter({ $0 }).count >= 2 {
                    for offset in 0..<3 where beyondMinus2s[i + offset] {
                        let idx = i + offset
                        if isNotAlreadyFlagged(flags, index: idx, rulePrefix: "Rule 2") {
                            flags.append(SpecialCauseFlag(
                                spcID: nextSPCID(),
                                dataPointIndex: idx,
                                value: result.values[idx],
                                rule: "Rule 2 — 2 of 3 consecutive points beyond -2σ"
                            ))
                        }
                    }
                }
            }
        }

        // Rule 3: 4 of 5 consecutive points beyond ±1σ on same side
        if result.values.count >= 5 {
            for i in 0..<(result.values.count - 4) {
                let windowAbove = (0..<5).map { beyondPlus1s[i + $0] }
                if windowAbove.filter({ $0 }).count >= 4 {
                    for offset in 0..<5 where beyondPlus1s[i + offset] {
                        let idx = i + offset
                        if isNotAlreadyFlagged(flags, index: idx, rulePrefix: "Rule 3") {
                            flags.append(SpecialCauseFlag(
                                spcID: nextSPCID(),
                                dataPointIndex: idx,
                                value: result.values[idx],
                                rule: "Rule 3 — 4 of 5 consecutive points beyond +1σ"
                            ))
                        }
                    }
                }

                let windowBelow = (0..<5).map { beyondMinus1s[i + $0] }
                if windowBelow.filter({ $0 }).count >= 4 {
                    for offset in 0..<5 where beyondMinus1s[i + offset] {
                        let idx = i + offset
                        if isNotAlreadyFlagged(flags, index: idx, rulePrefix: "Rule 3") {
                            flags.append(SpecialCauseFlag(
                                spcID: nextSPCID(),
                                dataPointIndex: idx,
                                value: result.values[idx],
                                rule: "Rule 3 — 4 of 5 consecutive points beyond -1σ"
                            ))
                        }
                    }
                }
            }
        }

        // Rule 4: 8 consecutive points on one side of centre line
        if result.values.count >= 8 {
            for i in 0..<(result.values.count - 7) {
                let windowAbove = Array(aboveCL[i..<(i + 8)])
                if windowAbove.allSatisfy({ $0 }) {
                    for offset in 0..<8 {
                        let idx = i + offset
                        if isNotAlreadyFlagged(flags, index: idx, rulePrefix: "Rule 4") {
                            flags.append(SpecialCauseFlag(
                                spcID: nextSPCID(),
                                dataPointIndex: idx,
                                value: result.values[idx],
                                rule: "Rule 4 — 8 consecutive points above centre line"
                            ))
                        }
                    }
                }

                let windowBelow = Array(belowCL[i..<(i + 8)])
                if windowBelow.allSatisfy({ $0 }) {
                    for offset in 0..<8 {
                        let idx = i + offset
                        if isNotAlreadyFlagged(flags, index: idx, rulePrefix: "Rule 4") {
                            flags.append(SpecialCauseFlag(
                                spcID: nextSPCID(),
                                dataPointIndex: idx,
                                value: result.values[idx],
                                rule: "Rule 4 — 8 consecutive points below centre line"
                            ))
                        }
                    }
                }
            }
        }

        // ====== Full Nelson Rules (paid tier) ======
        guard includeNelson else { return flags }

        // Nelson Rule 2: 9 consecutive points on same side of centre (vs 8 in Western Electric)
        if result.values.count >= 9 {
            for i in 0..<(result.values.count - 8) {
                let windowAbove = Array(aboveCL[i..<(i + 9)])
                if windowAbove.allSatisfy({ $0 }) {
                    for offset in 0..<9 {
                        let idx = i + offset
                        if isNotAlreadyFlagged(flags, index: idx, rulePrefix: "Nelson 2") {
                            flags.append(SpecialCauseFlag(
                                spcID: nextSPCID(), dataPointIndex: idx, value: result.values[idx],
                                rule: "Nelson Rule 2 — 9 consecutive points above centre line"
                            ))
                        }
                    }
                }
                let windowBelow = Array(belowCL[i..<(i + 9)])
                if windowBelow.allSatisfy({ $0 }) {
                    for offset in 0..<9 {
                        let idx = i + offset
                        if isNotAlreadyFlagged(flags, index: idx, rulePrefix: "Nelson 2") {
                            flags.append(SpecialCauseFlag(
                                spcID: nextSPCID(), dataPointIndex: idx, value: result.values[idx],
                                rule: "Nelson Rule 2 — 9 consecutive points below centre line"
                            ))
                        }
                    }
                }
            }
        }

        // Nelson Rule 3: 6 consecutive points trending up or down
        if result.values.count >= 6 {
            for i in 0..<(result.values.count - 5) {
                let window = Array(result.values[i..<(i + 6)])
                let increasing = zip(window, window.dropFirst()).allSatisfy { $0.1 > $0.0 }
                let decreasing = zip(window, window.dropFirst()).allSatisfy { $0.1 < $0.0 }
                if increasing || decreasing {
                    for offset in 0..<6 {
                        let idx = i + offset
                        if isNotAlreadyFlagged(flags, index: idx, rulePrefix: "Nelson 3") {
                            flags.append(SpecialCauseFlag(
                                spcID: nextSPCID(), dataPointIndex: idx, value: result.values[idx],
                                rule: increasing ? "Nelson Rule 3 — 6 consecutive points increasing" : "Nelson Rule 3 — 6 consecutive points decreasing"
                            ))
                        }
                    }
                }
            }
        }

        // Nelson Rule 4: 14 consecutive points alternating up and down
        if result.values.count >= 14 {
            for i in 0..<(result.values.count - 13) {
                let window = Array(result.values[i..<(i + 14)])
                let diffs = zip(window, window.dropFirst()).map { $0.1 - $0.0 }
                let alternates = zip(diffs, diffs.dropFirst()).allSatisfy { $0.0 * $0.1 < 0 }
                if alternates {
                    for offset in 0..<14 {
                        let idx = i + offset
                        if isNotAlreadyFlagged(flags, index: idx, rulePrefix: "Nelson 4") {
                            flags.append(SpecialCauseFlag(
                                spcID: nextSPCID(), dataPointIndex: idx, value: result.values[idx],
                                rule: "Nelson Rule 4 — 14 consecutive points alternating"
                            ))
                        }
                    }
                }
            }
        }

        // Nelson Rule 7: 15 consecutive points within ±1σ of centre
        if result.values.count >= 15 {
            let within1s = result.values.map { abs($0 - result.centreLine) < sigma }
            for i in 0..<(result.values.count - 14) {
                let window = Array(within1s[i..<(i + 15)])
                if window.allSatisfy({ $0 }) {
                    for offset in 0..<15 {
                        let idx = i + offset
                        if isNotAlreadyFlagged(flags, index: idx, rulePrefix: "Nelson 7") {
                            flags.append(SpecialCauseFlag(
                                spcID: nextSPCID(), dataPointIndex: idx, value: result.values[idx],
                                rule: "Nelson Rule 7 — 15 consecutive points within ±1σ"
                            ))
                        }
                    }
                }
            }
        }

        // Nelson Rule 8: 8 consecutive points beyond ±1σ (on either side)
        if result.values.count >= 8 {
            let beyond1s = result.values.map { abs($0 - result.centreLine) > sigma }
            for i in 0..<(result.values.count - 7) {
                if beyond1s[i..<(i + 8)].allSatisfy({ $0 }) {
                    for offset in 0..<8 {
                        let idx = i + offset
                        if isNotAlreadyFlagged(flags, index: idx, rulePrefix: "Nelson 8") {
                            flags.append(SpecialCauseFlag(
                                spcID: nextSPCID(), dataPointIndex: idx, value: result.values[idx],
                                rule: "Nelson Rule 8 — 8 consecutive points beyond ±1σ"
                            ))
                        }
                    }
                }
            }
        }

        return flags
    }
}
