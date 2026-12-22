//
//  WidgetProtocol.swift
//  Toque
//
//  Created by Anton Palgunov on 20/10/2018.
//  Copyright © 2018 Anton Palgunov. All rights reserved.
//

import Foundation

protocol Widget {
    static var name: String { get }
    static var identifier: String { get }
}

extension Timer {
    /// Widget timers live on the main run loop. Callers capture their owner weakly and
    /// invalidate the timer on release, including when only a preview was using a group.
    @MainActor static func widgetTimer(every interval: TimeInterval, mode: RunLoop.Mode = .default,
                                       action: @escaping @MainActor () -> Void) -> Timer {
        let timer = Timer(timeInterval: interval, repeats: true) { _ in
            MainActor.assumeIsolated { action() }
        }
        RunLoop.main.add(timer, forMode: mode)
        return timer
    }
}

/// One more try in half a minute when a request never reached the internet. Right after login or waking the Wi-Fi
/// is not there yet, and an item's next regular turn can be half an hour away.
final class NetworkRetry {
    private static let wait: TimeInterval = 30
    private var pending: DispatchWorkItem?

    /// A request replaced by a newer one ends in an error too, but the newer one is already on its way.
    static func isWorthIt(_ error: Error) -> Bool {
        (error as? URLError)?.code != .cancelled
    }

    /// On the main queue; only the last one asked for runs.
    func schedule(after error: Error, _ again: @escaping () -> Void) {
        guard Self.isWorthIt(error) else { return }
        pending?.cancel()
        let work = DispatchWorkItem(block: again)
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.wait, execute: work)
    }

    deinit { pending?.cancel() }
}
