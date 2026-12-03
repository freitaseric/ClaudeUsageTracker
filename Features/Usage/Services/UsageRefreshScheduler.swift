//
//  UsageRefreshScheduler 2.swift
//  ClaudeUsageTracker
//
//  Created by Eric Freitas Sampaio on 02/12/26.
//

import Foundation

@MainActor
final class UsageRefreshScheduler {
    private var timer: Timer?

    private let interval: TimeInterval

    init(interval: TimeInterval = 300) {
        self.interval = interval
    }

    func start(action: @escaping @MainActor () -> Void) {
        guard timer == nil else {
            return
        }

        timer = Timer.scheduledTimer(
            withTimeInterval: interval,
            repeats: true
        ) { _ in
            Task { @MainActor in
                action()
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    deinit {
        timer?.invalidate()
    }
}
