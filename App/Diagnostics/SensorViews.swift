import CoreLocation
import CoreMotion
import Observation
import SwiftUI
import UIKit

@Observable
final class MotionModel {
    var acceleration = "–"
    var rotation = "–"
    var magneticField = "–"
    var pressure = "–"
    var altitudeChange = "–"
    var near = false

    @ObservationIgnored private let motion = CMMotionManager()
    @ObservationIgnored private let altimeter = CMAltimeter()

    func start() {
        motion.startAccelerometerUpdates()
        motion.startGyroUpdates()
        motion.startMagnetometerUpdates()
        UIDevice.current.isProximityMonitoringEnabled = true

        if CMAltimeter.isRelativeAltitudeAvailable() {
            altimeter.startRelativeAltitudeUpdates(to: .main) { [weak self] data, _ in
                guard let data else { return }
                self?.pressure = String(format: "%.1f hPa", data.pressure.doubleValue * 10)
                self?.altitudeChange = String(format: "%+.1f m", data.relativeAltitude.doubleValue)
            }
        }
    }

    func read() {
        if let a = motion.accelerometerData?.acceleration {
            acceleration = vector(a.x, a.y, a.z, "g")
        }
        if let r = motion.gyroData?.rotationRate {
            rotation = vector(r.x, r.y, r.z, "rad/s")
        }
        if let m = motion.magnetometerData?.magneticField {
            magneticField = vector(m.x, m.y, m.z, "µT")
        }
        near = UIDevice.current.proximityState
    }

    func stop() {
        motion.stopAccelerometerUpdates()
        motion.stopGyroUpdates()
        motion.stopMagnetometerUpdates()
        altimeter.stopRelativeAltitudeUpdates()
        UIDevice.current.isProximityMonitoringEnabled = false
    }

    private func vector(_ x: Double, _ y: Double, _ z: Double, _ unit: String) -> String {
        String(format: "%.2f  %.2f  %.2f ", x, y, z) + unit
    }
}

struct SensorsView: View {
    @State private var model = MotionModel()

    var body: some View {
        List {
            Section("Motion (x, y, z)") {
                row("Accelerometer", model.acceleration)
                row("Gyroscope", model.rotation)
                row("Magnetometer (raw)", model.magneticField)
            }
            Section("Barometer") {
                row("Pressure", model.pressure)
                row("Height change", model.altitudeChange)
            }
            Section {
                row("Proximity", model.near ? "Near" : "Far")
            } footer: {
                Text("Cover the top of the phone. The screen turns off while something is near.")
            }
        }
        .task {
            model.start()
            while !Task.isCancelled {
                model.read()
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
        .onDisappear { model.stop() }
    }

    private func row(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
            Text(value)
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}

@Observable
final class CompassModel: NSObject, CLLocationManagerDelegate {
    var heading: Double?
    var isTrueNorth = false
    var denied = false

    @ObservationIgnored private let manager = CLLocationManager()

    func start() {
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
        manager.startUpdatingHeading()
    }

    func stop() {
        manager.stopUpdatingHeading()
        manager.stopUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        isTrueNorth = newHeading.trueHeading >= 0
        heading = isTrueNorth ? newHeading.trueHeading : newHeading.magneticHeading
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        denied = manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted
    }

    func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool {
        true
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

struct CompassView: View {
    @State private var model = CompassModel()
    private let cardinals = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]

    var body: some View {
        VStack(spacing: 24) {
            if let heading = model.heading {
                Image(systemName: "location.north.fill")
                    .font(.system(size: 140))
                    .foregroundStyle(.red)
                    .rotationEffect(.degrees(-heading))
                Text("\(Int(heading.rounded()) % 360)° \(cardinals[Int((heading + 22.5) / 45) % 8])")
                    .font(.largeTitle.bold().monospacedDigit())
                Text(model.isTrueNorth ? "True north" : "Magnetic north")
                    .foregroundStyle(.secondary)
            } else {
                Text(model.denied ? "Allow location access in Settings." : "Waiting for the compass…")
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
        .onAppear { model.start() }
        .onDisappear { model.stop() }
    }
}
