import Foundation

@main
enum PowerStatsTests {
    static func near(_ actual: Double, _ expected: Double, _ message: String) {
        precondition(abs(actual - expected) < 0.000001, "\(message): \(actual) != \(expected)")
    }

    static func main() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let base = ISO8601DateFormatter().date(from: "2026-12-12T04:00:00Z")!
        let suite = "LiteMonTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        func fresh(_ date: Date = base) -> PowerStats {
            defaults.removePersistentDomain(forName: suite)
            return PowerStats(defaults: defaults, now: date, calendar: calendar)
        }
        func sample(_ mah: Int, percent: Int = 50, battery: Bool = true,
                    watts: Double = 10, full: Int = 5000) -> PowerSample {
            PowerSample(onBattery: battery, percent: percent, currentMAh: mah, fullMAh: full, watts: watts)
        }
        func record(_ stats: inout PowerStats, _ sample: PowerSample?, _ offset: Double,
                    awake: Bool = true, start: Date = base) {
            stats.record(sample, now: start.addingTimeInterval(offset), uptime: offset,
                         screenOn: awake, maxGap: 8)
        }

        var stats = fresh()
        record(&stats, sample(2500), 0)
        record(&stats, sample(2499), 2)
        near(stats.today.screenOnSeconds, 2, "screen time")
        near(stats.today.usedPercent, 0.02, "raw capacity precision")
        near(stats.today.energyWh, 20 / 3600, "Wh conversion")

        record(&stats, nil, 3)
        record(&stats, nil, 3, awake: false)
        record(&stats, sample(2400), 3603)
        near(stats.session.usedPercent, 0.02, "sleep drain excluded")
        near(stats.session.screenOnSeconds, 3, "sleep time excluded")
        record(&stats, sample(2399), 3605)
        near(stats.session.usedPercent, 0.04, "wake establishes a fresh baseline")

        stats = fresh()
        record(&stats, sample(2500), 0)
        record(&stats, sample(2490, battery: false), 2)
        record(&stats, sample(2600, battery: false), 4)
        record(&stats, sample(2590), 6)
        near(stats.today.usedPercent, 0, "charging and power transitions excluded")
        record(&stats, sample(2589), 8)
        near(stats.today.usedPercent, 0.02, "discharge resumes after unplugging")

        stats = fresh()
        record(&stats, sample(2500), 0)
        record(&stats, sample(2000), 120)
        near(stats.today.screenOnSeconds, 0, "long sampling gap excluded")
        near(stats.today.usedPercent, 0, "gap drain excluded")
        record(&stats, sample(1999), 122)
        near(stats.today.usedPercent, 0.02, "baseline renewed after gap")

        stats = fresh()
        record(&stats, sample(-1, percent: 50, full: 0), 0)
        record(&stats, sample(-1, percent: 49, full: 0), 2)
        record(&stats, sample(2400, percent: 48), 4)
        record(&stats, sample(2399, percent: 48), 6)
        near(stats.today.usedPercent, 2.02, "integer fallback and raw telemetry recovery")

        stats = fresh()
        record(&stats, sample(1), 0)
        record(&stats, sample(0), 2)
        near(stats.today.usedPercent, 0.02, "empty battery is a valid raw reading")

        stats = fresh()
        record(&stats, sample(2500), 0)
        record(&stats, sample(2490, percent: 49, full: 4980), 2)
        near(stats.today.usedPercent, 0, "battery capacity recalibration excluded")

        let midnight = ISO8601DateFormatter().date(from: "2026-12-12T15:59:59Z")!
        stats = fresh(midnight)
        record(&stats, sample(2500), 0, start: midnight)
        record(&stats, sample(2499), 2, start: midnight)
        near(stats.today.screenOnSeconds, 1, "midnight time split")
        near(stats.today.usedPercent, 0.01, "midnight battery split")
        near(stats.today.energyWh, 10 / 3600, "midnight energy split")
        near(stats.session.screenOnSeconds, 2, "session survives midnight")

        stats.save(to: defaults)
        let restarted = PowerStats(defaults: defaults, now: midnight.addingTimeInterval(3), calendar: calendar)
        near(restarted.today.screenOnSeconds, 1, "same-day restore")
        near(restarted.session.usedPercent, 0.02, "session restore")
        let nextDay = PowerStats(defaults: defaults, now: midnight.addingTimeInterval(86403), calendar: calendar)
        near(nextDay.today.screenOnSeconds, 0, "next-day reset")
        nextDay.save(to: defaults)
        let restartedAgain = PowerStats(defaults: defaults, now: midnight.addingTimeInterval(86404), calendar: calendar)
        near(restartedAgain.today.screenOnSeconds, 0, "old daily totals never resurrect")
        near(restartedAgain.session.screenOnSeconds, 2, "session retained across days")

        stats = fresh()
        record(&stats, sample(2500), 0)
        record(&stats, sample(2499), 2)
        stats.reset(session: true)
        near(stats.session.screenOnSeconds, 0, "session reset")
        near(stats.today.screenOnSeconds, 2, "session reset preserves today")
        record(&stats, sample(2400), 4)
        near(stats.session.usedPercent, 0, "reset renews battery baseline")
        record(&stats, sample(2399), 6)
        stats.reset(session: false)
        near(stats.today.screenOnSeconds, 0, "today reset")
        near(stats.session.screenOnSeconds, 2, "today reset preserves session")

        stats = fresh()
        record(&stats, sample(2500, watts: -1), 0)
        record(&stats, sample(2499, watts: -1), 2)
        near(stats.today.energyWh, 0, "unavailable power does not invent energy")
        near(stats.today.screenOnSeconds, 2, "time continues without power telemetry")

        stats = fresh()
        record(&stats, sample(2500, watts: 10), 0)
        record(&stats, sample(2499, watts: 20), 2)
        record(&stats, nil, 4)
        near(stats.today.energyWh, 70 / 3600, "average power and final flush")

        _ = fresh()
        defaults.set("2026-12-11", forKey: "powerDayKey")
        defaults.set(100, forKey: "todayScreenOnSec")
        defaults.set(200, forKey: "sessionScreenOnSec")
        let migrated = PowerStats(defaults: defaults, now: base, calendar: calendar)
        near(migrated.today.screenOnSeconds, 0, "legacy stale day discarded")
        near(migrated.session.screenOnSeconds, 200, "legacy session imported")
        print("Passed: screen time, sleep/wake, charging, sampling gaps, fallback telemetry, empty battery, midnight, persistence, scoped reset, missing power, integration, legacy migration")
    }
}
