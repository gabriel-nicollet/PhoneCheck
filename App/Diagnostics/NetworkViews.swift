import Darwin
import Foundation
import SwiftUI

private struct InterfaceCounter {
    let name: String
    let received: UInt32
    let sent: UInt32
}

/// Byte counters for Wi-Fi (en0) and cellular (pdp_ip*) since the last restart.
private func readCounters() -> [InterfaceCounter] {
    var result: [InterfaceCounter] = []
    var list: UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&list) == 0 else { return result }
    defer { freeifaddrs(list) }

    var cursor = list
    while let entry = cursor {
        cursor = entry.pointee.ifa_next
        guard let address = entry.pointee.ifa_addr,
              address.pointee.sa_family == UInt8(AF_LINK),
              let data = entry.pointee.ifa_data else { continue }
        let name = String(cString: entry.pointee.ifa_name)
        guard name == "en0" || name.hasPrefix("pdp_ip") else { continue }
        let values = data.assumingMemoryBound(to: if_data.self).pointee
        result.append(InterfaceCounter(name: name,
                                       received: values.ifi_ibytes,
                                       sent: values.ifi_obytes))
    }
    return result
}

struct TrafficView: View {
    @State private var counters: [InterfaceCounter] = []
    @State private var downRate: UInt64 = 0
    @State private var upRate: UInt64 = 0

    var body: some View {
        List {
            Section("Right now") {
                LabeledContent("Download", value: size(downRate) + "/s")
                LabeledContent("Upload", value: size(upRate) + "/s")
            }
            totals("Wi-Fi since restart") { $0 == "en0" }
            totals("Cellular since restart") { $0 != "en0" }
            Section {
            } footer: {
                Text("Whole device, not per app. iOS counters can wrap around after 4 GB.")
            }
        }
        .task {
            counters = readCounters()
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                update()
            }
        }
    }

    private func totals(_ title: String, matching: (String) -> Bool) -> some View {
        let selected = counters.filter { matching($0.name) }
        let received = selected.reduce(UInt64(0)) { $0 + UInt64($1.received) }
        let sent = selected.reduce(UInt64(0)) { $0 + UInt64($1.sent) }
        return Section(title) {
            LabeledContent("Received", value: size(received))
            LabeledContent("Sent", value: size(sent))
        }
    }

    private func update() {
        let latest = readCounters()
        var down: UInt64 = 0
        var up: UInt64 = 0
        for counter in latest {
            guard let old = counters.first(where: { $0.name == counter.name }) else { continue }
            down += UInt64(counter.received &- old.received)
            up += UInt64(counter.sent &- old.sent)
        }
        downRate = down
        upRate = up
        counters = latest
    }

    private func size(_ bytes: UInt64) -> String {
        Int64(bytes).formatted(.byteCount(style: .file))
    }
}

private enum SpeedError: LocalizedError {
    case status(Int)

    var errorDescription: String? {
        switch self {
        case .status(let code): return "The test server answered with error \(code)."
        }
    }
}

struct SpeedTestView: View {
    @State private var latency = "–"
    @State private var download = "–"
    @State private var upload = "–"
    @State private var message = ""
    @State private var running = false
    @State private var test: Task<Void, Never>?

    var body: some View {
        List {
            Section {
                LabeledContent("Response time", value: latency)
                LabeledContent("Download", value: download)
                LabeledContent("Upload", value: upload)
            }
            Section {
                Button(running ? "Testing…" : "Start") {
                    test = Task { await run() }
                }
                .disabled(running)
                if !message.isEmpty { Text(message).foregroundStyle(.red) }
            } footer: {
                Text("Uses about 35 MB, so prefer Wi-Fi. One connection to Cloudflare's test server; fast links can read low.")
            }
        }
        .onDisappear { test?.cancel() }
    }

    private func run() async {
        running = true
        message = ""
        latency = "–"
        download = "–"
        upload = "–"
        let session = URLSession(configuration: .ephemeral)
        defer {
            running = false
            session.finishTasksAndInvalidate()
        }

        do {
            let ping = URL(string: "https://speed.cloudflare.com/__down?bytes=0")!
            _ = try await timed { try await session.data(from: ping) }
            let pingTime = try await timed { try await session.data(from: ping) }
            latency = "\(Int(pingTime.seconds * 1000)) ms"

            let down = URL(string: "https://speed.cloudflare.com/__down?bytes=25000000")!
            let downResult = try await timed { try await session.data(from: down) }
            download = megabits(downResult.data.count, downResult.seconds)

            var request = URLRequest(url: URL(string: "https://speed.cloudflare.com/__up")!)
            request.httpMethod = "POST"
            request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
            let body = Data(count: 10_000_000)
            let upResult = try await timed { try await session.upload(for: request, from: body) }
            upload = megabits(body.count, upResult.seconds)
        } catch {
            if !Task.isCancelled { message = error.localizedDescription }
        }
    }

    private func timed(_ work: () async throws -> (Data, URLResponse)) async throws -> (data: Data, seconds: Double) {
        let start = Date()
        let (data, response) = try await work()
        let seconds = Date().timeIntervalSince(start)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw SpeedError.status(http.statusCode)
        }
        return (data, seconds)
    }

    private func megabits(_ bytes: Int, _ seconds: Double) -> String {
        String(format: "%.1f Mbit/s", Double(bytes) * 8 / max(seconds, 0.001) / 1_000_000)
    }
}
