import AVFoundation
import SwiftUI
import UIKit

/// Full-screen color that follows the sound picked up by the microphone.
struct PickupLampView: View {
    @State private var level = 0.0
    @State private var hue = 0.6
    @State private var message = ""

    var body: some View {
        Color(hue: hue, saturation: 0.9, brightness: 0.12 + 0.88 * level)
            .ignoresSafeArea()
            .overlay {
                if !message.isEmpty {
                    Text(message)
                        .foregroundStyle(.white)
                        .padding()
                }
            }
            .toolbar(.hidden, for: .tabBar)
            .task { await run() }
    }

    private func run() async {
        guard await AVAudioApplication.requestRecordPermission() else {
            message = "Allow microphone access in Settings."
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement)
            try session.setActive(true)

            // Only the level is read. Nothing is saved.
            let recorder = try AVAudioRecorder(url: URL(fileURLWithPath: "/dev/null"), settings: [
                AVFormatIDKey: Int(kAudioFormatAppleLossless),
                AVSampleRateKey: 44_100.0,
                AVNumberOfChannelsKey: 1,
            ])
            recorder.isMeteringEnabled = true
            recorder.record()
            UIApplication.shared.isIdleTimerDisabled = true
            defer {
                recorder.stop()
                try? session.setActive(false)
                UIApplication.shared.isIdleTimerDisabled = false
            }

            while !Task.isCancelled {
                recorder.updateMeters()
                let decibels = Double(recorder.averagePower(forChannel: 0))
                let target = min(max((decibels + 55) / 50, 0), 1)
                // Smoothed on purpose, to avoid hard flashing.
                level = level * 0.8 + target * 0.2
                hue = (hue + 0.002 + level * 0.008).truncatingRemainder(dividingBy: 1)
                try? await Task.sleep(for: .milliseconds(50))
            }
        } catch {
            message = error.localizedDescription
        }
    }
}

final class TonePlayer {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()

    init() {
        engine.attach(player)
    }

    func start(frequency: Double) throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback)
        try session.setActive(true)

        let rate = 44_100.0
        guard let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(rate)),
              let samples = buffer.floatChannelData?[0] else { return }
        buffer.frameLength = AVAudioFrameCount(rate)
        // One second holds a whole number of cycles, so it loops without clicks.
        for i in 0..<Int(rate) {
            samples[i] = Float(sin(2 * Double.pi * frequency * Double(i) / rate))
        }

        engine.connect(player, to: engine.mainMixerNode, format: format)
        try engine.start()
        player.scheduleBuffer(buffer, at: nil, options: .loops, completionHandler: nil)
        player.play()
    }

    func stop() {
        player.stop()
        engine.stop()
    }
}

struct SpeakerCleanView: View {
    @State private var tone = TonePlayer()
    @State private var remaining = 0
    @State private var countdown: Task<Void, Never>?
    @State private var message = ""

    var body: some View {
        List {
            Section {
                if remaining > 0 {
                    Button("Stop (\(remaining) s left)", role: .destructive) { stop() }
                } else {
                    Button("Play for 30 seconds") { start() }
                }
                if !message.isEmpty { Text(message).foregroundStyle(.red) }
            } footer: {
                Text("A low 165 Hz tone that can help push water out of the speaker. Point the speaker down, keep the phone away from your ear, and lower the volume if it rattles. It won't reliably remove dust.")
            }
        }
        .onDisappear { stop() }
    }

    private func start() {
        do {
            try tone.start(frequency: 165)
        } catch {
            message = error.localizedDescription
            return
        }
        message = ""
        remaining = 30
        countdown = Task {
            while remaining > 0 {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                remaining -= 1
            }
            tone.stop()
        }
    }

    private func stop() {
        countdown?.cancel()
        tone.stop()
        remaining = 0
    }
}
