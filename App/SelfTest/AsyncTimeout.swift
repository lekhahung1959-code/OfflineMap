import Foundation

/// Runs a main-actor operation with a hard wall-clock limit.
///
/// The continuation is resumed exactly once. If the timeout wins, the operation
/// is cancelled and its eventual result is discarded.
@MainActor
enum AsyncTimeout {
    static func run<T: Sendable>(
        seconds: TimeInterval,
        operation: @escaping @MainActor () async -> T,
        onTimeout: @escaping @MainActor () -> T
    ) async -> T {
        let gate = Gate()
        let boundedSeconds = seconds.isFinite ? max(0.1, seconds) : 0.1
        let delay = UInt64(boundedSeconds * 1_000_000_000)
        return await withCheckedContinuation { continuation in
            let operationTask = Task { @MainActor in
                let value = await operation()
                guard !gate.finished else { return }
                gate.finished = true
                gate.timeoutTask?.cancel()
                continuation.resume(returning: value)
            }
            gate.operationTask = operationTask

            let timeoutTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: delay)
                guard !gate.finished else { return }
                gate.finished = true
                gate.operationTask?.cancel()
                continuation.resume(returning: onTimeout())
            }
            gate.timeoutTask = timeoutTask
        }
    }

    @MainActor
    private final class Gate {
        var finished = false
        var operationTask: Task<Void, Never>?
        var timeoutTask: Task<Void, Never>?
    }
}
