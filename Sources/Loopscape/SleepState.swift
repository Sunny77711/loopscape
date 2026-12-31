/// System sleep and display sleep can overlap and wake independently.
struct SleepState {
    var system = false
    var displays = false
    var isSuspended: Bool { system || displays }
}
