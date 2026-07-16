import Foundation

/// Simplest possible setup: nothing installed on the VPS. Each poll we shell out
/// to the system `ssh` binary (reusing the user's existing keys, ~/.ssh/config,
/// and ssh-agent), pipe a one-shot Python script to the server, and parse the
/// JSON it prints. Requires passwordless key-based SSH.
struct SSHExecProvider: SystemMetricsProvider {
    private let services: String

    init(credentialStore: CredentialStore, services: String = "nginx,docker") {
        // SSH auth is handled by ssh itself (keys/agent); no secret needed here.
        self.services = services
    }

    func fetchPayload(for server: Server) async throws -> ProviderPayload {
        let destination = server.providerConfig.sshHost ?? server.host
        guard !destination.isEmpty else { throw ProviderError.decodingFailed }

        let remoteCommand = "AGENT_SERVICES='\(services)' python3 -"
        let args = [
            "-o", "BatchMode=yes",
            "-o", "ConnectTimeout=6",
            "-o", "StrictHostKeyChecking=accept-new",
            destination,
            remoteCommand,
        ]

        let data = try await runSSH(arguments: args, stdin: RemoteSnapshotScript.python)
        do {
            return try JSONDecoder().decode(AgentSnapshotDTO.self, from: data).toPayload()
        } catch {
            throw ProviderError.decodingFailed
        }
    }

    /// Runs /usr/bin/ssh off the main thread, feeds the script via stdin, and
    /// returns stdout. Kills the process if it overruns.
    private func runSSH(arguments: [String], stdin: String) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
                process.arguments = arguments

                let stdinPipe = Pipe(), stdoutPipe = Pipe(), stderrPipe = Pipe()
                process.standardInput = stdinPipe
                process.standardOutput = stdoutPipe
                process.standardError = stderrPipe

                // Watchdog: SSH should honor ConnectTimeout, but guard anyway.
                let watchdog = DispatchWorkItem { if process.isRunning { process.terminate() } }
                DispatchQueue.global().asyncAfter(deadline: .now() + 12, execute: watchdog)

                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: ProviderError.unreachable(underlying: error))
                    return
                }

                // Tolerate EPIPE: with a command="…"-locked key the server runs
                // its own fixed script and never reads our stdin, so this write
                // may fail — that's fine, the JSON still comes back on stdout.
                try? stdinPipe.fileHandleForWriting.write(contentsOf: Data(stdin.utf8))
                try? stdinPipe.fileHandleForWriting.close()

                let out = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                _ = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                watchdog.cancel()

                if process.terminationStatus == 0, !out.isEmpty {
                    continuation.resume(returning: out)
                } else {
                    continuation.resume(throwing: ProviderError.timeout)
                }
            }
        }
    }
}
