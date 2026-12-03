internal import Darwin
internal import Foundation

/// Sends the suites' signals so that they are handled under ThreadSanitizer too.
///
/// A test runs on a dispatch worker, which keeps asynchronous signals blocked, so `kill(getpid(), _)` lands on the
/// main thread. ThreadSanitizer runs a signal only when its thread next passes a call it intercepts, and a main
/// thread parked in `mach_msg` never does: under TSan the handler never ran. Raised on a thread of its own that
/// unblocks it, the signal is handled at once, sanitizer or not, by the process's handler either way.
enum TestSignal {
    static func send(_ signal: Int32) {
        let sender = Thread {
            var unblocked = sigset_t()
            sigemptyset(&unblocked)
            sigaddset(&unblocked, signal)
            pthread_sigmask(SIG_UNBLOCK, &unblocked, nil)
            raise(signal)
        }
        sender.name = "TerminalKitTests.signal-sender"
        sender.start()
    }
}
