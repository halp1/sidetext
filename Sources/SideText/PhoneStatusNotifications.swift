/// Tracks whether SideText posted an outage while notifications were enabled.
struct PhoneStatusNotifications {
    private var offlineWasPosted = false

    mutating func shouldPost(online: Bool, enabled: Bool) -> Bool {
        if online {
            defer { offlineWasPosted = false }
            return enabled && offlineWasPosted
        }
        guard enabled, !offlineWasPosted else { return false }
        offlineWasPosted = true
        return true
    }
}
