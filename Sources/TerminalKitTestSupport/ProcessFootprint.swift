#if canImport(Darwin)
    import Darwin
#elseif canImport(Glibc)
    import Glibc
#elseif canImport(Musl)
    import Musl
#endif

/// Reads the process's physical footprint.
public enum ProcessFootprint {
    /// The process's current physical footprint in bytes, or `nil` if the kernel would not say.
    public static func bytes() -> UInt64? {
        #if canImport(Darwin)
            var info = task_vm_info_data_t()
            var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
            let result = withUnsafeMutablePointer(to: &info) { pointer in
                pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                    task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), rebound, &count)
                }
            }
            return result == KERN_SUCCESS ? info.phys_footprint : nil
        #else
            return nil
        #endif
    }

    /// Runs `body` and returns how much the footprint grew while it ran.
    ///
    /// A negative result means the footprint fell, which is possible and is not clamped: pretending a
    /// measurement went the other way would hide the real number.
    public static func growth(over body: () -> Void) -> Int? {
        // One warm-up pass, so lazily-initialised state inside the measured region is not counted as
        // growth caused by the region.
        body()
        guard let before = bytes() else { return nil }
        body()
        guard let after = bytes() else { return nil }
        return Int(after) - Int(before)
    }
}
