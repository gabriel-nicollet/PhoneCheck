import Darwin
import Network
import Observation
import UIKit
import WidgetKit

@MainActor
@Observable
final class SystemStats {
    var thermal = ProcessInfo.processInfo.thermalState
    var cpuUsage: Double?
    var memoryUsed: UInt64?
    let memoryTotal = ProcessInfo.processInfo.physicalMemory
    var batteryLevel: Float = -1
    var batteryState = UIDevice.BatteryState.unknown
    var storageFree: Int64?
    var storageTotal: Int64?
    var brightness: Double = 0
    var lowPowerMode = false
    var awakeTime: TimeInterval = 0
    var network = "…"
    var resolution = "…"
    var maxRefreshRate = 0

    let cores = ProcessInfo.processInfo.processorCount
    let systemVersion = UIDevice.current.systemVersion
    let modelIdentifier: String = {
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) {
            String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
        }
    }()

    @ObservationIgnored private var pathMonitor: NWPathMonitor?
    @ObservationIgnored private let host = mach_host_self()
    @ObservationIgnored private var previousTicks: [UInt32]?

    func refresh() {
        let newThermal = ProcessInfo.processInfo.thermalState
        if newThermal != thermal {
            thermal = newThermal
            WidgetCenter.shared.reloadAllTimelines()
        }
        readCPU()
        readMemory()
        readBattery()
        readStorage()
        readDevice()
        readNetwork()
    }

    private func readDevice() {
        lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        awakeTime = ProcessInfo.processInfo.systemUptime
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
        let screen = scene.screen
        brightness = Double(screen.brightness)
        resolution = "\(Int(screen.nativeBounds.width)) × \(Int(screen.nativeBounds.height))"
        maxRefreshRate = screen.maximumFramesPerSecond
    }

    private func readNetwork() {
        guard let monitor = pathMonitor else {
            let monitor = NWPathMonitor()
            monitor.start(queue: DispatchQueue.global(qos: .utility))
            pathMonitor = monitor
            return
        }
        let path = monitor.currentPath
        if path.status != .satisfied {
            network = "Offline"
        } else if path.usesInterfaceType(.wifi) {
            network = "Wi-Fi"
        } else if path.usesInterfaceType(.cellular) {
            network = "Cellular"
        } else {
            network = "Other"
        }
    }

    private func readCPU() {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(
            MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return }

        // Order: user, system, idle, nice
        let ticks = [info.cpu_ticks.0, info.cpu_ticks.1, info.cpu_ticks.2, info.cpu_ticks.3]
        if let previous = previousTicks {
            let delta = zip(ticks, previous).map { Double($0 &- $1) }
            let total = delta.reduce(0, +)
            if total > 0 {
                cpuUsage = (total - delta[2]) / total
            }
        }
        previousTicks = ticks
    }

    private func readMemory() {
        var info = vm_statistics64()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        var pageSize: vm_size_t = 0
        guard result == KERN_SUCCESS,
              host_page_size(host, &pageSize) == KERN_SUCCESS else { return }

        let pages = UInt64(info.active_count)
            + UInt64(info.wire_count)
            + UInt64(info.compressor_page_count)
        memoryUsed = pages * UInt64(pageSize)
    }

    private func readBattery() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        batteryLevel = UIDevice.current.batteryLevel
        batteryState = UIDevice.current.batteryState
    }

    private func readStorage() {
        let url = URL(fileURLWithPath: NSHomeDirectory())
        let values = try? url.resourceValues(forKeys: [
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeTotalCapacityKey,
        ])
        storageFree = values?.volumeAvailableCapacityForImportantUsage
        storageTotal = values?.volumeTotalCapacity.map { Int64($0) }
    }
}
