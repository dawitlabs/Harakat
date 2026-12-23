import AVFoundation

nonisolated enum AudioEvents {
    static func onInterruption(_ action: @escaping @MainActor () -> Void) -> [Task<Void, Never>] {
        [AVAudioSession.interruptionNotification, AVAudioSession.routeChangeNotification].map { name in
            Task { @MainActor in
                for await mustStop in NotificationCenter.default.notifications(named: name).map(shouldStop) where mustStop {
                    action()
                }
            }
        }
    }

    private static func shouldStop(_ notification: Notification) -> Bool {
        if let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt {
            return AVAudioSession.InterruptionType(rawValue: raw) == .began
        }
        if let raw = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt {
            return AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable
        }
        return false
    }
}
