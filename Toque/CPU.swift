//
//  CPU.swift
//  Toque
//
//  Adapted from SystemEye by zixun (https://github.com/zixun/SystemEye), MIT License.
//

import Foundation

private let HOST_CPU_LOAD_INFO_COUNT: mach_msg_type_number_t =
    UInt32(MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size)

/// The whole system's CPU use, from the kernel's tick counters between two readings.
enum CPU {
    typealias Usage = (system: Double, user: Double, idle: Double, nice: Double)

    /// The host port, asked for once: every `mach_host_self()` adds a reference to it that nothing releases.
    private static let host = mach_host_self()
    private static let lock = NSLock()
    private static var loadPrevious = host_cpu_load_info()
    private static var lastUsage: Usage = (0, 0, 100, 0)

    /// Percentages since the previous call (since boot on the first). The CPU items read it on their own queues.
    static func systemUsage() -> Usage {
        lock.lock()
        defer { lock.unlock() }
        guard let load = hostCPULoadInfo() else { return lastUsage }
        defer { loadPrevious = load }
        guard let usage = usage(from: loadPrevious, to: load) else { return lastUsage }
        lastUsage = usage
        return usage
    }

    /// The share of each kind of tick between two readings, or nil when no tick passed. The counters are 32
    /// bits and wrap after weeks of uptime, so the differences wrap with them instead of trapping.
    static func usage(from previous: host_cpu_load_info, to load: host_cpu_load_info) -> Usage? {
        let user = Double(load.cpu_ticks.0 &- previous.cpu_ticks.0)
        let system = Double(load.cpu_ticks.1 &- previous.cpu_ticks.1)
        let idle = Double(load.cpu_ticks.2 &- previous.cpu_ticks.2)
        let nice = Double(load.cpu_ticks.3 &- previous.cpu_ticks.3)
        let total = user + system + idle + nice
        guard total > 0 else { return nil }
        return (system / total * 100, user / total * 100, idle / total * 100, nice / total * 100)
    }

    private static func hostCPULoadInfo() -> host_cpu_load_info? {
        var size = HOST_CPU_LOAD_INFO_COUNT
        var info = host_cpu_load_info()
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(size)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &size)
            }
        }
        return result == KERN_SUCCESS ? info : nil
    }
}
