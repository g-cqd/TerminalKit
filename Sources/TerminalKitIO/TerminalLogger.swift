import Foundation

#if canImport(os)
    import os
#endif

/// Runtime diagnostics through `os.Logger` on Apple platforms and stderr fallback on Linux.
public enum TerminalLogger: Sendable {
    #if canImport(os)
        private static let osLogger = Logger(subsystem: "com.kittytui", category: "runtime")
    #endif

    public static func fault(_ message: String) {
        #if canImport(os)
            osLogger.fault("\(message, privacy: .private)")
        #endif
    }

    public static func error(_ message: String) {
        #if canImport(os)
            osLogger.error("\(message, privacy: .private)")
        #endif
    }

    public static func warning(_ message: String) {
        #if canImport(os)
            osLogger.warning("\(message, privacy: .private)")
        #endif
    }

    public static func debug(_ message: String) {
        #if canImport(os)
            osLogger.debug("\(message, privacy: .private)")
        #endif
    }

    /// Logs `message` at the fault level without redaction.
    public static func fault(public message: String) {
        #if canImport(os)
            osLogger.fault("\(message, privacy: .public)")
        #endif
    }

    /// Logs `message` at the error level without redaction.
    public static func error(public message: String) {
        #if canImport(os)
            osLogger.error("\(message, privacy: .public)")
        #endif
    }

    /// Logs `message` at the warning level without redaction.
    public static func warning(public message: String) {
        #if canImport(os)
            osLogger.warning("\(message, privacy: .public)")
        #endif
    }

    /// Logs `message` at the debug level without redaction.
    public static func debug(public message: String) {
        #if canImport(os)
            osLogger.debug("\(message, privacy: .public)")
        #endif
    }

    /// Logs `message` redacted at the error level and writes it in full to stderr, for the user's shell.
    public static func stderr(_ message: String) {
        #if canImport(os)
            osLogger.error("\(message, privacy: .private)")
        #endif
        FileHandle.standardError.write(Data((message + "\n").utf8))
    }
}
