//
//  NetworkBarItem.swift
//  Toque
//
//  Created by Anton Palgunov on 23/02/2019.
//  Copyright © 2019 Anton Palgunov. All rights reserved.
//

import Foundation

/// Bytes through the Mac's network ports (Wi-Fi, Ethernet, a phone's cable), read from the system's counters.
/// Traffic that never leaves the Mac (lo0) and the virtual interfaces (a VPN's utun, AirDrop's awdl, bridges)
/// are left out: what a VPN carries already goes through a port, encrypted, and would count twice.
enum NetworkTraffic {
    struct Bytes: Equatable {
        var received: UInt64
        var sent: UInt64
    }

    /// en0, en1...: every port that reaches a network is named like this on a Mac.
    static func isPort(_ name: String) -> Bool {
        name.hasPrefix("en") && name.count > 2 && name.dropFirst(2).allSatisfy { $0.isASCII && $0.isNumber }
    }

    /// The counters of each port since it came up, or nil when the system did not answer.
    static func counters() -> [String: Bytes]? {
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var length = 0
        guard sysctl(&mib, UInt32(mib.count), nil, &length, nil, 0) == 0, length > 0 else { return nil }
        var buffer = [UInt8](repeating: 0, count: length)
        guard sysctl(&mib, UInt32(mib.count), &buffer, &length, nil, 0) == 0 else { return nil }

        var ports: [String: Bytes] = [:]
        buffer.withUnsafeBytes { raw in
            var offset = 0
            while offset + MemoryLayout<if_msghdr>.size <= length {
                let header = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr.self)
                guard header.ifm_msglen > 0 else { return }
                if Int32(header.ifm_type) == RTM_IFINFO2, offset + MemoryLayout<if_msghdr2>.size <= length {
                    let message = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                    var name = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
                    if if_indextoname(UInt32(message.ifm_index), &name) != nil, isPort(String(cString: name)) {
                        ports[String(cString: name)] = Bytes(received: message.ifm_data.ifi_ibytes, sent: message.ifm_data.ifi_obytes)
                    }
                }
                offset += Int(header.ifm_msglen)
            }
        }
        return ports
    }

    /// macOS gives apps the counter's low 32 bits, so it goes back to 0 every 4 GB. A counter that went down from
    /// its upper half went around; one that went down from below it started again.
    private static func added(from old: UInt64, to new: UInt64) -> UInt64 {
        if new >= old { return new - old }
        let around = UInt64(UInt32.max) + 1
        guard old < around, old - new > around / 2 else { return 0 }
        return new + around - old
    }

    /// Bytes per second between two readings. A port that has just appeared, or whose counter started again,
    /// adds nothing to this reading instead of everything it ever carried.
    static func speed(from old: [String: Bytes], to new: [String: Bytes], seconds: Double) -> Bytes {
        guard seconds > 0 else { return Bytes(received: 0, sent: 0) }
        var received: UInt64 = 0
        var sent: UInt64 = 0
        for (port, now) in new {
            guard let before = old[port] else { continue }
            received += added(from: before.received, to: now.received)
            sent += added(from: before.sent, to: now.sent)
        }
        return Bytes(received: UInt64(Double(received) / seconds), sent: UInt64(Double(sent) / seconds))
    }
}

class NetworkBarItem: CustomButtonTouchBarItem, Widget {
    static var name: String = "network"
    static var identifier: String = "io.github.jotage0410.toque.network"
    
    private let flip: Bool
    private let units: String
    private var timer: Timer?
    private var last: (counters: [String: NetworkTraffic.Bytes], time: TimeInterval)?
    
    init(identifier: NSTouchBarItem.Identifier, flip: Bool = false, units: String) {
        self.flip = flip
        self.units = units
        super.init(identifier: identifier, title: " ")
        update()
        timer = Timer.widgetTimer(every: 1, mode: .common) { [weak self] in self?.update() }
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func update() {
        guard let counters = NetworkTraffic.counters() else { return }
        let time = ProcessInfo.processInfo.systemUptime
        if let last {
            let speed = NetworkTraffic.speed(from: last.counters, to: counters, seconds: time - last.time)
            setTitle(up: getHumanizeSize(speed: speed.sent), down: getHumanizeSize(speed: speed.received))
        }
        last = (counters, time)
    }

    deinit { timer?.invalidate() }

    func getHumanizeSize(speed: UInt64) -> String {
        let humanText: String
        
        func speedB(speed: UInt64)-> String {
            return String(format: "%.0f", Double(speed)) + " B/s"
        }
        
        func speedKB(speed: UInt64)-> String {
            return String(format: "%.1f", Double(speed) / 1024) + " KB/s"
        }
        
        func speedMB(speed: UInt64)-> String {
            return String(format: "%.1f", Double(speed) / (1024 * 1024)) + " MB/s"
        }
        
        func speedGB(speed: UInt64)-> String {
            return String(format: "%.2f", Double(speed) / (1024 * 1024 * 1024)) + " GB/s"
        }
        
        switch self.units {
        case "B/s":
            humanText = speedB(speed: speed)
        case "KB/s":
            humanText = speedKB(speed: speed)
        case "MB/s":
            humanText = speedMB(speed: speed)
        case "GB/s":
            humanText = speedGB(speed: speed)
        default:
            if speed < 1024 {
                humanText = speedB(speed: speed)
            } else if speed < (1024 * 1024) {
                humanText = speedKB(speed: speed)
            } else if speed < (1024 * 1024 * 1024) {
                humanText = speedMB(speed: speed)
            } else {
                humanText = speedGB(speed: speed)
            }
        }

        return humanText
    }
    
    func appendUpSpeed(appendString: NSMutableAttributedString, up: String, titleFont: NSFont, newStr: Bool = false) {
        appendString.append(NSMutableAttributedString(
            string: newStr ? "\n↑" : "↑",
            attributes: [
                NSAttributedString.Key.foregroundColor: NSColor.blue,
                NSAttributedString.Key.font: titleFont,
                ]))
        
        appendString.append(NSMutableAttributedString(
            string: up,
            attributes: [
                NSAttributedString.Key.font: titleFont,
                ]))
    }
    
    func appendDownSpeed(appendString: NSMutableAttributedString, down: String, titleFont: NSFont, newStr: Bool = false) {
        appendString.append(NSMutableAttributedString(
            string: newStr ? "\n↓" : "↓",
            attributes: [
                NSAttributedString.Key.foregroundColor: NSColor.red,
                NSAttributedString.Key.font: titleFont,
                ]))
            
            appendString.append(NSMutableAttributedString(
                string: down,
                attributes: [
                    NSAttributedString.Key.font: titleFont
                ]))
    }
    
    func setTitle(up: String, down: String) {
        let titleFont = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: NSFont.Weight.light)
        
        let newTitle: NSMutableAttributedString = NSMutableAttributedString(string: "")
        
        if (self.flip) {
            appendUpSpeed(appendString: newTitle, up: up, titleFont: titleFont)
            appendDownSpeed(appendString: newTitle, down: down, titleFont: titleFont, newStr: true)
        } else {
            appendDownSpeed(appendString: newTitle, down: down, titleFont: titleFont)
            appendUpSpeed(appendString: newTitle, up: up, titleFont: titleFont, newStr: true)
        }
        
        
        self.attributedTitle = newTitle
    }
}
