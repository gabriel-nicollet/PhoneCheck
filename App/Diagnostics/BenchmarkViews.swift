import Charts
import Darwin
import SwiftUI

struct BenchmarkResult: Codable, Identifiable {
    var id = UUID()
    let date: Date
    let singleCore: Double
    let multiCore: Double
    let memory: Double
    let diskWrite: Double
    let diskRead: Double
    let thermal: String

    static let key = "benchmark.history"

    static func decode(_ data: Data) -> [BenchmarkResult] {
        (try? JSONDecoder().decode([BenchmarkResult].self, from: data)) ?? []
    }
}

enum Benchmark {
    static func run() -> BenchmarkResult {
        let single = spin(seconds: 2)
        let multi = multiCore(seconds: 2)
        let memory = memorySpeed()
        let disk = diskSpeed()
        return BenchmarkResult(date: .now,
                               singleCore: single,
                               multiCore: multi,
                               memory: memory,
                               diskWrite: disk.write,
                               diskRead: disk.read,
                               thermal: ProcessInfo.processInfo.thermalState.label)
    }

    /// Millions of loop iterations per second on one thread.
    private static func spin(seconds: Double) -> Double {
        var x: UInt64 = 0x9E37_79B9_7F4A_7C15
        var rounds = 0
        let start = DispatchTime.now().uptimeNanoseconds
        let end = start + UInt64(seconds * 1e9)
        while DispatchTime.now().uptimeNanoseconds < end {
            for i in 0..<100_000 {
                x = x &* 6_364_136_223_846_793_005 &+ UInt64(i)
                x ^= x >> 29
            }
            rounds += 1
        }
        let elapsed = Double(DispatchTime.now().uptimeNanoseconds - start) / 1e9
        // Using x stops the compiler from removing the loop.
        if x == 42 { print(x) }
        return Double(rounds) * 0.1 / elapsed
    }

    private static func multiCore(seconds: Double) -> Double {
        let lock = NSLock()
        var total = 0.0
        DispatchQueue.concurrentPerform(iterations: ProcessInfo.processInfo.processorCount) { _ in
            let score = spin(seconds: seconds)
            lock.lock()
            total += score
            lock.unlock()
        }
        return total
    }

    /// Copy speed in GB/s.
    private static func memorySpeed() -> Double {
        let size = 64 << 20
        let source = UnsafeMutableRawPointer.allocate(byteCount: size, alignment: 16)
        let target = UnsafeMutableRawPointer.allocate(byteCount: size, alignment: 16)
        defer {
            source.deallocate()
            target.deallocate()
        }
        source.initializeMemory(as: UInt8.self, repeating: 1, count: size)
        target.initializeMemory(as: UInt8.self, repeating: 0, count: size)

        var copies = 0
        let start = Date()
        while Date().timeIntervalSince(start) < 1 {
            target.copyMemory(from: source, byteCount: size)
            copies += 1
        }
        let elapsed = Date().timeIntervalSince(start)
        if target.load(as: UInt8.self) == 42 { print(copies) }
        return Double(copies) * Double(size) / elapsed / 1e9
    }

    /// Write and read speed in MB/s with a temporary 128 MB file, bypassing the cache.
    private static func diskSpeed() -> (write: Double, read: Double) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("benchmark.bin")
        defer { try? FileManager.default.removeItem(at: url) }
        let chunk = Data(repeating: 0xA5, count: 8 << 20)
        let chunks = 16
        let megabytes = Double(chunk.count * chunks) / 1e6

        do {
            _ = FileManager.default.createFile(atPath: url.path, contents: nil)
            let writer = try FileHandle(forWritingTo: url)
            _ = fcntl(writer.fileDescriptor, F_NOCACHE, 1)
            let writeStart = Date()
            for _ in 0..<chunks { try writer.write(contentsOf: chunk) }
            try writer.synchronize()
            let writeTime = Date().timeIntervalSince(writeStart)
            try writer.close()

            let reader = try FileHandle(forReadingFrom: url)
            _ = fcntl(reader.fileDescriptor, F_NOCACHE, 1)
            let readStart = Date()
            while let data = try reader.read(upToCount: chunk.count), !data.isEmpty {}
            let readTime = Date().timeIntervalSince(readStart)
            try reader.close()

            return (megabytes / max(writeTime, 0.001), megabytes / max(readTime, 0.001))
        } catch {
            return (0, 0)
        }
    }
}

struct PerformanceTestView: View {
    @AppStorage(BenchmarkResult.key) private var history = Data()
    @State private var running = false

    private var latest: BenchmarkResult? { BenchmarkResult.decode(history).last }

    var body: some View {
        List {
            Section {
                Button(running ? "Testing, about 10 seconds…" : "Start") { start() }
                    .disabled(running)
            } footer: {
                Text("Scores are only comparable with other runs of this app. Keep it open during the test.")
            }
            if let result = latest {
                Section("Last result") {
                    LabeledContent("CPU single core", value: String(format: "%.0f", result.singleCore))
                    LabeledContent("CPU all cores", value: String(format: "%.0f", result.multiCore))
                    LabeledContent("Memory copy", value: String(format: "%.1f GB/s", result.memory))
                    LabeledContent("Storage write", value: String(format: "%.0f MB/s", result.diskWrite))
                    LabeledContent("Storage read", value: String(format: "%.0f MB/s", result.diskRead))
                    LabeledContent("Thermal state after", value: result.thermal)
                }
            }
        }
    }

    private func start() {
        running = true
        Task {
            let result = await Task.detached(priority: .userInitiated) { Benchmark.run() }.value
            var results = BenchmarkResult.decode(history)
            results.append(result)
            history = (try? JSONEncoder().encode(Array(results.suffix(20)))) ?? Data()
            running = false
        }
    }
}

private enum Metric: String, CaseIterable, Identifiable {
    case single = "1 core"
    case multi = "All"
    case memory = "RAM"
    case write = "Write"
    case read = "Read"

    var id: String { rawValue }

    func value(of result: BenchmarkResult) -> Double {
        switch self {
        case .single: return result.singleCore
        case .multi: return result.multiCore
        case .memory: return result.memory
        case .write: return result.diskWrite
        case .read: return result.diskRead
        }
    }
}

struct BenchmarkChartView: View {
    @AppStorage(BenchmarkResult.key) private var history = Data()
    @State private var metric = Metric.single

    var body: some View {
        let results = BenchmarkResult.decode(history)
        List {
            if results.isEmpty {
                Text("Run the Performance Test first.")
            } else {
                Picker("Metric", selection: $metric) {
                    ForEach(Metric.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)

                Chart(Array(results.enumerated()), id: \.element.id) { item in
                    BarMark(x: .value("Run", "\(item.offset + 1)"),
                            y: .value("Score", metric.value(of: item.element)))
                }
                .frame(height: 260)

                Button("Clear history", role: .destructive) { history = Data() }
            }
        }
    }
}
