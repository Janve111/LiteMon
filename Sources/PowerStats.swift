import Foundation

struct PowerSample {
    var onBattery: Bool
    var percent: Int
    var currentMAh: Int
    var fullMAh: Int
    var watts: Double
}

struct PowerTotals: Codable {
    var screenOnSeconds = 0.0
    var usedPercent = 0.0
    var energyWh = 0.0

    mutating func add(seconds: Double, percent: Double, wh: Double) {
        screenOnSeconds += seconds
        usedPercent += percent
        energyWh += wh
    }
}

// Only totals are persisted. Sampling baselines never survive sleep or app restarts.
struct PowerStats {
    private struct Saved: Codable {
        var day: String
        var today: PowerTotals
        var session: PowerTotals
    }

    private(set) var today = PowerTotals()
    private(set) var session = PowerTotals()
    private var day: String
    private var lastUptime: TimeInterval?
    private var lastDate: Date?
    private var lastSample: PowerSample?
    private let calendar: Calendar

    init(defaults: UserDefaults, now: Date = Date(), calendar: Calendar = .current) {
        self.calendar = calendar
        day = Self.dayKey(now, calendar)
        if let data = defaults.data(forKey: "powerStatsV1"),
           let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            session = saved.session
            if saved.day == day { today = saved.today }
        } else {
            // Import the unfinished implementation's totals once.
            func legacy(_ prefix: String) -> PowerTotals {
                PowerTotals(screenOnSeconds: max(0, defaults.double(forKey: prefix + "ScreenOnSec")),
                            usedPercent: max(0, defaults.double(forKey: prefix + "UsedPercent")),
                            energyWh: max(0, defaults.double(forKey: prefix + "EnergyWh")))
            }
            session = legacy("session")
            if defaults.string(forKey: "powerDayKey") == day { today = legacy("today") }
        }
    }

    private static func dayKey(_ date: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    func save(to defaults: UserDefaults) {
        if let data = try? JSONEncoder().encode(Saved(day: day, today: today, session: session)) {
            defaults.set(data, forKey: "powerStatsV1")
        }
    }

    mutating func breakInterval() {
        lastUptime = nil
        lastDate = nil
        lastSample = nil
    }

    mutating func reset(session resetSession: Bool) {
        if resetSession { session = PowerTotals() } else { today = PowerTotals() }
        breakInterval()
    }

    mutating func record(_ sample: PowerSample?, now: Date, uptime: TimeInterval,
                         screenOn: Bool, maxGap: TimeInterval) {
        let currentDay = Self.dayKey(now, calendar)
        if currentDay != day {
            day = currentDay
            today = PowerTotals()
        }
        guard screenOn else { breakInterval(); return }
        defer {
            lastUptime = uptime
            lastDate = now
            lastSample = sample
        }
        guard let previousUptime = lastUptime, let previousDate = lastDate else { return }
        let seconds = uptime - previousUptime
        guard seconds > 0, seconds <= maxGap else { return }

        var percent = 0.0
        if let previous = lastSample, let current = sample,
           previous.onBattery, current.onBattery {
            if previous.currentMAh >= 0, current.currentMAh >= 0,
               previous.fullMAh > 0, current.fullMAh > 0 {
                let drop = previous.currentMAh - current.currentMAh
                if current.fullMAh == previous.fullMAh,
                   drop > 0, Double(drop) < Double(current.fullMAh) / 2 {
                    percent = Double(drop) * 100 / Double(current.fullMAh)
                }
            } else if previous.percent >= 0, current.percent >= 0 {
                let drop = previous.percent - current.percent
                if drop > 0, drop < 50 { percent = Double(drop) }
            }
        }

        // Trapezoidal integration; use the previous power at a final sleep/quit flush.
        var wh = 0.0
        if let previous = lastSample, previous.watts >= 0, previous.watts < 500 {
            let currentWatts = sample?.watts ?? previous.watts
            if currentWatts >= 0, currentWatts < 500 {
                wh = (previous.watts + currentWatts) / 2 * seconds / 3600
            }
        }
        session.add(seconds: seconds, percent: percent, wh: wh)

        // Split the sampling interval at local midnight, including DST transitions.
        let wallSeconds = now.timeIntervalSince(previousDate)
        let todayFraction: Double
        if Self.dayKey(previousDate, calendar) == currentDay {
            todayFraction = 1
        } else if wallSeconds > 0 {
            todayFraction = min(1, max(0, now.timeIntervalSince(calendar.startOfDay(for: now)) / wallSeconds))
        } else {
            todayFraction = 0
        }
        today.add(seconds: seconds * todayFraction, percent: percent * todayFraction, wh: wh * todayFraction)
    }
}
