import AVFoundation

/// A soft tone at each turn of the breath, so the ring can be followed with the eyes shut. Generated, never bundled:
/// a sine at the phase's pitch, its volume ramped up and down (never switched, so it cannot click).
@MainActor
final class CravingTones {
    static let shared = CravingTones()
    private var engine: AVAudioEngine?
    private var player: AVAudioPlayerNode?
    private let rate = 44_100.0

    /// Called from the Start tap, so the audio session is awake before the first tone is due.
    func wake() {
        guard engine == nil else { return }
        try? AVAudioSession.sharedInstance().setCategory(.ambient)   // follows the silent switch
        try? AVAudioSession.sharedInstance().setActive(true)
        let e = AVAudioEngine(), p = AVAudioPlayerNode()
        e.attach(p)
        e.connect(p, to: e.mainMixerNode, format: AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1))
        do { try e.start(); engine = e; player = p } catch { engine = nil; player = nil }
    }

    func stop() { player?.stop(); engine?.stop(); engine = nil; player = nil }

    func play(_ phase: String) {
        guard Store.shared.flag("breathSound"), let hz = People.breathHz[phase] else { return }
        wake()
        guard let player, let engine, engine.isRunning,
              let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(rate * 0.6)) else { return }
        let n = Int(rate * 0.6)
        buffer.frameLength = AVAudioFrameCount(n)
        let s = buffer.floatChannelData![0]
        let floor = 0.0001, peak = 0.09
        for i in 0..<n {
            let t = Double(i) / rate
            // exponential ramp 0.0001 → 0.09 over 0.05 s, then back down to 0.0001 by 0.55 s
            let g: Double = t < 0.05 ? floor * pow(peak / floor, t / 0.05)
                : t < 0.55 ? peak * pow(floor / peak, (t - 0.05) / 0.5) : floor
            s[i] = Float(g * sin(2 * .pi * hz * t))
        }
        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: .interrupts)
        player.play()
    }
}
