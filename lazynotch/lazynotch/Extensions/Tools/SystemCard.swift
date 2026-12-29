import Darwin
import IOKit.ps
import SwiftUI

/// How busy the Mac is, measured only while its card is on screen.
nonisolated struct SystemReading: Equatable, Sendable {
    /// 0...1; nil until there are two looks to compare.
    var processor: Double?
    var memoryUsed: UInt64 = 0
    var memoryTotal: UInt64 = 0
    var diskFree: Int64?
    var diskTotal: Int64?
    var battery: Battery?
    /// Bytes a second.
    var down: Double?
    var up: Double?

    struct Battery: Equatable, Sendable {
        var level: Double
        var isCharging: Bool
        var isPluggedIn: Bool
        /// Until empty, or until full while charging; nil while macOS is still working it out.
        var minutes: Int?
    }

    static let sample = SystemReading(
        processor: 0.24, memoryUsed: 14_600_000_000, memoryTotal: 25_769_803_776, diskFree: 368_000_000_000, diskTotal: 994_000_000_000,
        battery: Battery(level: 0.82, isCharging: false, isPluggedIn: false, minutes: 312), down: 1_240_000, up: 86_000
    )

    /// Counters that only mean something against an earlier look.
    struct Counters: Equatable, Sendable {
        var busy: UInt64 = 0
        var idle: UInt64 = 0
        /// By interface: each counts in 32 bits and starts over at 4 GB.
        var traffic: [String: Traffic] = [:]
        var at = Date.distantPast

        struct Traffic: Equatable, Sendable { var received: UInt32, sent: UInt32 }
    }

    /// The share of processor time spent busy between two looks.
    static func processor(from old: Counters, to new: Counters) -> Double? {
        guard new.busy >= old.busy, new.idle >= old.idle else { return nil }
        let busy = Double(new.busy - old.busy), all = busy + Double(new.idle - old.idle)
        return all > 0 ? busy / all : nil
    }

    static func speed(from old: Counters, to new: Counters) -> (down: Double, up: Double)? {
        let seconds = new.at.timeIntervalSince(old.at)
        guard seconds > 0, seconds < 60 else { return nil }
        var down = 0.0, up = 0.0
        for (name, now) in new.traffic {
            guard let before = old.traffic[name] else { continue }
            down += Double(now.received &- before.received)
            up += Double(now.sent &- before.sent)
        }
        return (down / seconds, up / seconds)
    }

    @concurrent static func now(after old: Counters?) async -> (SystemReading, Counters) {
        var reading = SystemReading()
        let ticks = ticks()
        let counters = Counters(busy: ticks.busy, idle: ticks.idle, traffic: traffic(), at: Date())
        if let old {
            reading.processor = processor(from: old, to: counters)
            let speed = speed(from: old, to: counters)
            reading.down = speed?.down
            reading.up = speed?.up
        }
        reading.memoryTotal = ProcessInfo.processInfo.physicalMemory
        reading.memoryUsed = memoryUsed()
        let disk = try? URL(fileURLWithPath: "/").resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey])
        reading.diskFree = disk?.volumeAvailableCapacityForImportantUsage
        reading.diskTotal = disk?.volumeTotalCapacity.map(Int64.init)
        reading.battery = battery()
        return (reading, counters)
    }

    private static func ticks() -> (busy: UInt64, idle: UInt64) {
        var load = host_cpu_load_info(), count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &load) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count) }
        }
        guard result == KERN_SUCCESS else { return (0, 0) }
        return (UInt64(load.cpu_ticks.0) + UInt64(load.cpu_ticks.1) + UInt64(load.cpu_ticks.3), UInt64(load.cpu_ticks.2))
    }

    /// What Activity Monitor calls Memory Used: apps, wired and compressed.
    private static func memoryUsed() -> UInt64 {
        var info = vm_statistics64(), count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count) }
        }
        guard result == KERN_SUCCESS else { return 0 }
        let apps = UInt64(info.internal_page_count) - min(UInt64(info.purgeable_count), UInt64(info.internal_page_count))
        return (apps + UInt64(info.wire_count) + UInt64(info.compressor_page_count)) * UInt64(getpagesize())
    }

    private static func traffic() -> [String: Counters.Traffic] {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0 else { return [:] }
        defer { freeifaddrs(first) }
        var result: [String: Counters.Traffic] = [:]
        for item in sequence(first: first, next: { $0?.pointee.ifa_next }) {
            guard let entry = item?.pointee, entry.ifa_addr?.pointee.sa_family == UInt8(AF_LINK), let data = entry.ifa_data else { continue }
            let name = String(cString: entry.ifa_name)
            // Wi-Fi and cable; a tunnel's bytes would be counted twice.
            guard name.hasPrefix("en") else { continue }
            let link = data.assumingMemoryBound(to: if_data.self).pointee
            result[name] = .init(received: link.ifi_ibytes, sent: link.ifi_obytes)
        }
        return result
    }

    private static func battery() -> Battery? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(), let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in list {
            guard let facts = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  facts[kIOPSTypeKey] as? String == kIOPSInternalBatteryType, let level = facts[kIOPSCurrentCapacityKey] as? Int, let full = facts[kIOPSMaxCapacityKey] as? Int, full > 0 else { continue }
            let isCharging = facts[kIOPSIsChargingKey] as? Bool ?? false
            let minutes = facts[isCharging ? kIOPSTimeToFullChargeKey : kIOPSTimeToEmptyKey] as? Int
            return Battery(level: Double(level) / Double(full), isCharging: isCharging, isPluggedIn: facts[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue, minutes: minutes.flatMap { $0 > 0 ? $0 : nil })
        }
        return nil
    }
}

struct SystemCard: View {
    @State private var reading = SystemReading()
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        ToolFrame(title: "System", icon: "gauge.with.dots.needle.50percent", trailing: { EmptyView() }) {
            VStack(alignment: .leading, spacing: 7 * panelScale) {
                line("cpu", "Processor", share: reading.processor, value: reading.processor.map { Text($0, format: .percent.precision(.fractionLength(0))) })
                if reading.memoryTotal > 0 {
                    line("memorychip", "Memory", share: Double(reading.memoryUsed) / Double(reading.memoryTotal),
                         value: Text("\(Self.memory(reading.memoryUsed)) of \(Self.memory(reading.memoryTotal))"))
                }
                if let free = reading.diskFree, let total = reading.diskTotal, total > 0 {
                    line("internaldrive", "Disk", share: 1 - Double(free) / Double(total), value: Text("\(free.formatted(.byteCount(style: .file, allowedUnits: [.gb, .tb]))) free"))
                }
                if let battery = reading.battery {
                    line(battery.isPluggedIn ? "battery.100percent.bolt" : "battery.75percent", "Battery", share: battery.level, value: Text(verbatim: Self.words(battery)))
                }
                network
            }
        }
        .task {
            guard !CaptureMode.isOn else { return reading = .sample }
            var last: SystemReading.Counters?
            while !Task.isCancelled {
                var (next, counters) = await SystemReading.now(after: last)
                last = counters
                // macOS repeats its last count when programs ask too often; the figure then stays as it was.
                next.processor = next.processor ?? reading.processor
                reading = next
                // The first look has nothing to compare with, so the second comes soon.
                try? await Task.sleep(for: reading.processor == nil ? .milliseconds(500) : .seconds(2))
            }
        }
    }

    private var network: some View {
        HStack(spacing: 7 * panelScale) {
            icon("network")
            Text("Network").foregroundColor(TerminalColors.secondaryText)
            Spacer(minLength: 8 * panelScale)
            if let down = reading.down, let up = reading.up {
                speed("arrow.down", down, "Download")
                speed("arrow.up", up, "Upload")
            }
        }
        .panelFont(size: 12) { $0.monospacedDigit() }
        .foregroundColor(TerminalColors.primaryText)
    }

    private func speed(_ symbol: String, _ bytes: Double, _ label: LocalizedStringKey) -> some View {
        HStack(spacing: 3 * panelScale) {
            Image(systemName: symbol).panelIcon(size: 9, weight: .semibold).foregroundColor(TerminalColors.secondaryText)
            Text(verbatim: Self.speed(bytes))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(verbatim: Self.speed(bytes)))
    }

    private func line(_ symbol: String, _ title: LocalizedStringKey, share: Double?, value: Text?) -> some View {
        VStack(spacing: 4 * panelScale) {
            HStack(spacing: 7 * panelScale) {
                icon(symbol)
                Text(title).foregroundColor(TerminalColors.secondaryText)
                Spacer(minLength: 8 * panelScale)
                value?.foregroundColor(TerminalColors.primaryText).lineLimit(1)
            }
            .panelFont(size: 12) { $0.monospacedDigit() }
            Capsule().fill(NightPalette.slateDeep)
                .overlay { Capsule().fill(NightPalette.ink.opacity(0.7)).scaleEffect(x: min(max(share ?? 0, 0), 1), anchor: .leading) }
                .clipShape(Capsule())
                .frame(height: 3 * panelScale)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }

    private func icon(_ symbol: String) -> some View {
        Image(systemName: symbol).panelIcon(size: 11, weight: .medium).foregroundColor(TerminalColors.secondaryText).frame(width: 18 * panelScale).accessibilityHidden(true)
    }

    static func memory(_ bytes: UInt64) -> String { Int64(bytes).formatted(.byteCount(style: .memory, allowedUnits: .gb)) }
    static func speed(_ bytes: Double) -> String {
        String(localized: "\(Int64(max(bytes, 0)).formatted(.byteCount(style: .file, allowedUnits: [.kb, .mb, .gb], spellsOutZero: false)))/s", comment: "Network speed, for example 1.2 MB/s")
    }

    static func words(_ battery: SystemReading.Battery) -> String {
        let level = battery.level.formatted(.percent.precision(.fractionLength(0)))
        guard let minutes = battery.minutes, battery.isCharging || !battery.isPluggedIn else { return level }
        let time = Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
        return battery.isCharging ? String(localized: "\(level), full in \(time)") : String(localized: "\(level), \(time) left")
    }
}
