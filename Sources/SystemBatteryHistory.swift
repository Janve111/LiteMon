import Foundation
import Darwin

struct SystemBatteryUsage {
    let updatedAt: Date
    let screenOnSeconds: Double?
    let usedPercent: Double?

    // These are the daily buckets returned to System Settings > Battery.
    // Negative values mean missing data, never zero usage.
    init?(dictionary: [String: Any], queriedAt: Date? = nil) {
        func valid(_ value: Any?) -> Double? {
            guard let number = value as? NSNumber else { return nil }
            let value = number.doubleValue
            return value.isFinite && value >= 0 ? value : nil
        }
        let usage = dictionary["UsageTimes_10d_86400"] as? [String: Any]
        let screenBuckets = usage?["PLBatteryUIGraphByBucket"] as? [Any]
        let drainBuckets = dictionary["UISOCDrain_10d_86400"] as? [[String: Any]]
        let screenSeconds = valid(screenBuckets?.last)
        screenOnSeconds = screenSeconds.flatMap { $0 <= 26 * 3600 ? $0 : nil }
        usedPercent = valid(drainBuckets?.last?["PLBatteryUIEnergyKey"])
        guard screenOnSeconds != nil || usedPercent != nil else { return nil }
        if let timestamp = valid(dictionary["PLBatteryUIQueryTime"]), timestamp > 0 {
            updatedAt = Date(timeIntervalSince1970: timestamp)
        } else if let queriedAt = queriedAt {
            updatedAt = queriedAt
        } else {
            // An undated cache must not be presented as today's history.
            return nil
        }
    }
}

// macOS does not expose this history through the public IOPowerSources API.
// Query the same PowerLog service as the Battery settings pane when available,
// then fall back to its dated snapshot. Never start a separate usage counter.
final class SystemBatteryHistory {
    private typealias Query = @convention(c) (Int16, CFString, CFDictionary) -> Unmanaged<CFDictionary>?
    private static let library = dlopen(
        "/System/Library/PrivateFrameworks/PowerLog.framework/Versions/A/PowerLog", RTLD_LAZY | RTLD_LOCAL)
    static let cacheURL = URL(fileURLWithPath: "/var/db/powerlog/Library/BatteryLife/Debug/BatteryUI.plist")

    static func read(now: Date = Date()) -> SystemBatteryUsage? {
        if let library = library, let symbol = dlsym(library, "PLQueryRegistered") {
            let query = unsafeBitCast(symbol, to: Query.self)
            let calendar = Calendar.current
            if let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) {
                let endTime = end.timeIntervalSince1970
                // Request the same 10 daily buckets as the system's 10-day chart.
                // The last bucket is the day of this query; no rolling 24h/day mixing.
                let payload: [String: Any] = [
                    "UsageTimes_10d_86400": ["start": endTime - 864000, "end": endTime, "bucket": 86400, "enum": 8],
                    "UISOCDrain_10d_86400": ["start": endTime - 864000, "end": endTime, "bucket": 86400, "enum": 6]
                ]
                if let result = query(50, "BatteryQueryForResponderService" as CFString, payload as CFDictionary) {
                    let dictionary = result.takeRetainedValue() as NSDictionary
                    if let usage = SystemBatteryUsage(dictionary: dictionary as? [String: Any] ?? [:], queriedAt: now) {
                        return usage
                    }
                }
            }
        }
        guard let data = try? Data(contentsOf: cacheURL),
              let dictionary = (try? PropertyListSerialization.propertyList(from: data, options: [], format: nil)) as? [String: Any]
        else { return nil }
        return SystemBatteryUsage(dictionary: dictionary)
    }
}
