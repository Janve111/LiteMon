import Foundation

@main
enum SystemBatteryHistoryTests {
    static func main() {
        let timestamp = 1700000000.0
        let fixture: [String: Any] = [
            "PLBatteryUIQueryTime": timestamp,
            "UsageTimes_10d_86400": ["PLBatteryUIGraphByBucket": [3600, -1, 7200], "PLBatteryUIGraphTotal": 10800],
            "UsageTimes_24hr_3600": ["PLBatteryUIGraphTotal": 99999],
            "UISOCDrain_10d_86400": [["PLBatteryUIEnergyKey": 20], ["PLBatteryUIEnergyKey": 0], ["PLBatteryUIEnergyKey": 150]]
        ]
        let usage = SystemBatteryUsage(dictionary: fixture)!
        precondition(usage.screenOnSeconds == 7200, "Read the last daily bucket, not the 10-day or rolling total")
        precondition(usage.usedPercent == 150, "System daily drain can exceed one charge")
        precondition(usage.updatedAt.timeIntervalSince1970 == timestamp, "Preserve the system timestamp")

        var changed = fixture
        changed["UsageTimes_10d_86400"] = ["PLBatteryUIGraphByBucket": [5000, -1]]
        let missingScreen = SystemBatteryUsage(dictionary: changed)!
        precondition(missingScreen.screenOnSeconds == nil, "Never substitute an older day's screen time")
        precondition(missingScreen.usedPercent == 150)
        changed["UISOCDrain_10d_86400"] = [["PLBatteryUIEnergyKey": -1]]
        precondition(SystemBatteryUsage(dictionary: changed) == nil, "Missing is not zero")
        changed["UsageTimes_10d_86400"] = ["PLBatteryUIGraphByBucket": [0]]
        changed["UISOCDrain_10d_86400"] = [["PLBatteryUIEnergyKey": 0]]
        let zero = SystemBatteryUsage(dictionary: changed)!
        precondition(zero.screenOnSeconds == 0 && zero.usedPercent == 0, "Real zero is retained")

        changed.removeValue(forKey: "PLBatteryUIQueryTime")
        precondition(SystemBatteryUsage(dictionary: changed) == nil, "Undated disk caches are rejected")
        let now = Date(timeIntervalSince1970: timestamp + 1800)
        precondition(SystemBatteryUsage(dictionary: changed, queriedAt: now)?.updatedAt == now, "Live query can supply its timestamp")
        precondition(SystemBatteryUsage(dictionary: fixture, queriedAt: now)?.updatedAt.timeIntervalSince1970 == timestamp, "A live request never relabels dated old data")
        precondition(SystemBatteryUsage(dictionary: [:]) == nil)
        changed["UsageTimes_10d_86400"] = "schema changed"
        changed["UISOCDrain_10d_86400"] = "schema changed"
        precondition(SystemBatteryUsage(dictionary: changed, queriedAt: now) == nil, "Unknown system format fails without fabricated counters")

        if CommandLine.arguments.contains("--system") {
            if let system = SystemBatteryHistory.read() {
                print("System history: screen=\(String(describing: system.screenOnSeconds)) seconds, drain=\(String(describing: system.usedPercent))%, updated=\(system.updatedAt)")
            } else {
                fatalError("System history unavailable on this Mac")
            }
        }
        print("Passed: daily bucket selection, system timestamp, charging cycles, missing/zero values, stale cache, unknown format")
    }
}
