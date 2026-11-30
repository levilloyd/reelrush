import AVFoundation

/// Background music: original chiptune tunes synthesised in code (no audio files), one per season plus
/// the fair, the cold sea and the warm seas. Tracks crossfade when you move between them. N toggles music.
enum Track: String, CaseIterable { case spring, summer, fall, winter, fair, coldSea, warmSea }

final class Music {
    static let shared = Music()
    /// Snapshot and self-test runs stay silent.
    static var disabled = false

    private let engine = AVAudioEngine()
    private let players = [AVAudioPlayerNode(), AVAudioPlayerNode()]
    private var active = 0
    private var started = false
    private var current: Track?
    private var cache: [Track: AVAudioPCMBuffer] = [:]
    private var fadeTimer: Timer?
    private let rate = 22_050.0
    private lazy var format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)!

    var enabled: Bool {
        get { UserDefaults.standard.object(forKey: "ReelRushMusic") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "ReelRushMusic") }
    }

    func toggle() {
        enabled.toggle()
        if enabled { let t = current; current = nil; if let t { play(t) } } else { fade(to: nil) }
    }

    func play(_ t: Track) {
        guard !Self.disabled, enabled, t != current else { return }
        current = t
        guard startEngine() else { return }
        let buf = cache[t] ?? render(Self.song(t))
        cache[t] = buf
        let next = players[1 - active]
        next.stop()
        next.volume = 0
        next.scheduleBuffer(buf, at: nil, options: .loops)
        next.play()
        fade(to: 1 - active)
        active = 1 - active
    }

    private func startEngine() -> Bool {
        if started { return true }
        for p in players { engine.attach(p); engine.connect(p, to: engine.mainMixerNode, format: format) }
        engine.mainMixerNode.outputVolume = 0.55
        do { try engine.start(); started = true } catch { return false }
        return true
    }

    /// Fades the given player in (and the other out) over ~1.5 s; nil fades everything out.
    private func fade(to index: Int?) {
        fadeTimer?.invalidate()
        var step = 0
        let steps = 30
        let startVols = players.map(\.volume)
        fadeTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            step += 1
            let k = Float(step) / Float(steps)
            for (i, p) in self.players.enumerated() {
                let target: Float = i == index ? 1 : 0
                p.volume = startVols[i] + (target - startVols[i]) * k
            }
            if step >= steps {
                timer.invalidate()
                for (i, p) in self.players.enumerated() where i != index { p.stop() }
            }
        }
    }

    // MARK: - Songs

    enum Wave { case square, pulse, triangle, sine, bell }

    struct Song {
        let bpm: Double
        let lead: String, leadWave: Wave, leadVol: Float
        let bass: String, bassWave: Wave
        let harmony: String?
        let drums: String?   // per eighth note: k = kick, s = snare, h = hat, . = rest
    }

    /// Notes are "NAME+OCTAVE:BEATS" separated by spaces; "R" is a rest.
    static func song(_ t: Track) -> Song {
        switch t {
        case .spring:
            return Song(bpm: 112,
                lead: "E5:1 G5:1 C6:2 B5:1 A5:1 G5:2 A5:1 G5:1 E5:1 D5:1 C5:2 R:2 D5:1 E5:1 F5:2 E5:1 D5:1 C5:2 E5:1 D5:1 C5:1 B4:1 C5:4 "
                    + "G4:1 C5:1 E5:2 D5:1 C5:1 A4:2 F4:1 A4:1 C5:2 B4:1 A4:1 G4:2 A4:1 B4:1 C5:1 D5:1 E5:2 G5:2 F5:1 E5:1 D5:1 B4:1 C5:4",
                leadWave: .square, leadVol: 0.16,
                bass: "C3:2 G3:2 C3:2 G3:2 A2:2 E3:2 A2:2 E3:2 F2:2 C3:2 F2:2 C3:2 G2:2 D3:2 C3:4 C3:2 G3:2 C3:2 G3:2 F2:2 C3:2 G2:2 D3:2 A2:2 E3:2 F2:2 G2:2 G2:2 D3:2 C3:4",
                bassWave: .triangle, harmony: nil, drums: "k.h.s.h.k.h.s.h.")
        case .summer:
            return Song(bpm: 124,
                lead: "F5:0.5 A5:0.5 C6:1 A5:0.5 F5:1.5 G5:1 A5:1 Bb5:1 A5:1 G5:1 F5:1 E5:1 F5:1 G5:2 C5:2 "
                    + "D5:0.5 F5:0.5 A5:1 G5:0.5 F5:1.5 E5:1 F5:1 G5:1 C5:1 D5:1 E5:1 F5:4 A5:2",
                leadWave: .pulse, leadVol: 0.15,
                bass: "F2:1 F3:1 C3:1 F3:1 Bb2:1 Bb3:1 F3:1 Bb3:1 C3:1 C4:1 G3:1 C4:1 F2:1 F3:1 C3:1 A3:1 D3:1 D4:1 A3:1 D4:1 Bb2:1 Bb3:1 F3:1 Bb3:1 C3:1 C4:1 G3:1 E3:1 F2:1 F3:1 C3:1 F3:1",
                bassWave: .triangle, harmony: nil, drums: "k.hsk.hsk.hsk.hs")
        case .fall:
            return Song(bpm: 96,
                lead: "D5:1.5 E5:0.5 F5:1 A5:1 G5:2 F5:1 E5:1 D5:1.5 C5:0.5 D5:1 F5:1 E5:4 "
                    + "A4:1 D5:1 F5:1 E5:1 D5:2 C5:2 Bb4:1 C5:1 D5:1 F5:1 E5:2 A4:2 G4:1 A4:1 C5:1 D5:1 D5:4 R:4 R:4",
                leadWave: .triangle, leadVol: 0.2,
                bass: "D3:4 A2:4 Bb2:4 C3:4 D3:4 A2:4 G2:4 A2:4 D3:4 F3:4 G2:4 A2:4",
                bassWave: .sine, harmony: "F4:4 E4:4 F4:4 E4:4 F4:4 E4:4 D4:4 C#4:4 F4:4 A4:4 D4:4 C#4:4", drums: "k...h...k...h...")
        case .winter:
            return Song(bpm: 80,
                lead: "A5:2 E5:1 C5:1 B4:2 C5:1 D5:1 E5:3 R:1 C5:2 A4:2 D5:2 C5:1 B4:1 C5:2 A4:2 R:4 "
                    + "E5:2 G5:1 E5:1 D5:2 C5:2 B4:2 G4:2 A4:4 C5:2 B4:1 A4:1 G#4:2 B4:2 A4:4 R:4 R:4",
                leadWave: .bell, leadVol: 0.22,
                bass: "A2:8 F2:8 D2:8 E2:8 A2:8 G2:8 F2:8 E2:8",
                bassWave: .sine, harmony: "C4:8 A3:8 F3:8 G#3:8 C4:8 B3:8 A3:8 G#3:8", drums: nil)
        case .fair:
            return Song(bpm: 140,
                lead: "G5:1 B5:1 D6:1 B5:1 C6:1 A5:1 F#5:1 D5:1 G5:1 B5:1 D6:1 G6:1 F#6:2 R:2 E5:1 G5:1 C6:1 E6:1 D6:1 B5:1 G5:1 B5:1 "
                    + "A5:1 G5:1 F#5:1 A5:1 G5:2 R:2 B5:1 A5:1 G5:1 E5:1 D5:1 G5:1 B5:1 D6:1 C6:1 B5:1 A5:1 F#5:1 G5:4",
                leadWave: .square, leadVol: 0.14,
                bass: "G2:1 D3:1 G2:1 D3:1 D2:1 A2:1 D2:1 A2:1 G2:1 D3:1 G2:1 D3:1 D2:1 A2:1 D2:1 A2:1 C3:1 G3:1 C3:1 G3:1 G2:1 D3:1 G2:1 D3:1 D2:1 A2:1 D2:1 A2:1 G2:1 D3:1 G2:1 D3:1 "
                    + "E2:1 B2:1 E2:1 B2:1 G2:1 D3:1 G2:1 D3:1 C3:1 G3:1 D3:1 A3:1 G2:1 D3:1 G2:2",
                bassWave: .triangle, harmony: nil, drums: "k.s.k.s.k.s.kks.")
        case .coldSea:
            return Song(bpm: 72,
                lead: "E5:3 B4:1 D5:2 E5:2 G5:4 F#5:2 D5:2 E5:6 R:2 B4:3 C5:1 D5:2 B4:2 A4:4 G4:2 F#4:2 E4:8 G4:3 A4:1 B4:2 D5:2 E5:4 D5:2 B4:2",
                leadWave: .triangle, leadVol: 0.2,
                bass: "E2:8 C2:8 G2:8 B1:8 E2:8 C2:8 D2:8 B1:8",
                bassWave: .sine, harmony: "G3:8 G3:8 B3:8 F#3:8 G3:8 E3:8 F#3:8 D#3:8", drums: nil)
        case .warmSea:
            return Song(bpm: 104,
                lead: "D5:0.5 F5:0.5 Bb5:1 A5:0.5 F5:1 D5:1.5 Eb5:0.5 G5:0.5 C6:1 Bb5:0.5 G5:1 Eb5:1.5 F5:0.5 A5:0.5 C6:1 A5:0.5 F5:1 Eb5:1.5 D5:2 Bb4:2 "
                    + "C5:0.5 D5:0.5 Eb5:1 G5:1 F5:1 D5:1 Eb5:1 C5:1 D5:1 Bb4:1 Bb4:4",
                leadWave: .bell, leadVol: 0.24,
                bass: "Bb2:1.5 F3:0.5 Bb2:1 F3:1 Eb3:1.5 Bb3:0.5 Eb3:1 Bb2:1 F3:1.5 C4:0.5 F3:1 C3:1 Bb2:1.5 F3:0.5 Bb2:2 "
                    + "Eb3:1.5 Bb3:0.5 Eb3:1 G3:1 Bb2:1.5 F3:0.5 Bb2:1 D3:1 F3:1.5 C4:0.5 F3:1 A3:1 Bb2:1.5 F3:0.5 Bb2:2",
                bassWave: .triangle, harmony: nil, drums: "k.hhs.hhk.hhs.hk")
        }
    }

    /// Self-test helpers: beat lengths of each line, and a rendered buffer's size and loudest sample.
    static func beats(_ line: String) -> Double { parse(line).reduce(0) { $0 + $1.1 } }
    func debugRender(_ t: Track) -> (frames: Int, peak: Float, finite: Bool) {
        let b = render(Self.song(t))
        let data = UnsafeBufferPointer(start: b.floatChannelData![0], count: Int(b.frameLength))
        return (Int(b.frameLength), data.map { abs($0) }.max() ?? 0, data.allSatisfy { $0.isFinite })
    }

    // MARK: - Synthesis

    private static func midi(_ name: Substring) -> Int? {
        let names = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11]
        var s = name
        guard let first = s.first, var n = names[String(first)] else { return nil }
        s.removeFirst()
        if s.first == "#" { n += 1; s.removeFirst() } else if s.first == "b" { n -= 1; s.removeFirst() }
        guard let oct = Int(s) else { return nil }
        return (oct + 1) * 12 + n
    }

    private static func parse(_ line: String) -> [(Int?, Double)] {
        line.split(separator: " ").compactMap { tok in
            let parts = tok.split(separator: ":")
            guard parts.count == 2, let beats = Double(parts[1]) else { return nil }
            return (parts[0] == "R" ? nil : midi(parts[0]), beats)
        }
    }

    private func voice(_ out: inout [Float], _ line: String, _ wave: Wave, vol: Float, bpm: Double, total: Int) {
        let beat = 60 / bpm * rate
        var pos = 0.0
        while Int(pos) < total {
            for (note, beats) in Self.parse(line) {
                let len = Int(beats * beat)
                if let m = note {
                    let f = 440 * pow(2, Double(m - 69) / 12)
                    let start = Int(pos)
                    for i in 0..<len where start + i < total {
                        let t = Double(i) / rate
                        let ph = (t * f).truncatingRemainder(dividingBy: 1)
                        var s: Double
                        switch wave {
                        case .square: s = ph < 0.5 ? 1 : -1
                        case .pulse: s = ph < 0.25 ? 1 : -1
                        case .triangle: s = 4 * abs(ph - 0.5) - 1
                        case .sine: s = sin(2 * .pi * ph)
                        case .bell: s = sin(2 * .pi * ph) * 0.8 + sin(4 * .pi * ph) * 0.2
                        }
                        // Envelope: quick attack, gentle decay, release at the end of the note
                        let attack = min(1, t / 0.008)
                        let decay = wave == .bell ? exp(-t * 3) : max(0.55, 1 - t * 1.2)
                        let release = min(1, Double(len - i) / (0.04 * rate))
                        out[start + i] += Float(s * attack * decay * release) * vol
                    }
                }
                pos += Double(len)
            }
            if Self.parse(line).isEmpty { break }
        }
    }

    private func render(_ song: Song) -> AVAudioPCMBuffer {
        // Loop length = the lead line's length
        let beats = Self.parse(song.lead).reduce(0) { $0 + $1.1 }
        let total = Int(beats * 60 / song.bpm * rate)
        var out = [Float](repeating: 0, count: total)
        voice(&out, song.lead, song.leadWave, vol: song.leadVol, bpm: song.bpm, total: total)
        voice(&out, song.bass, song.bassWave, vol: 0.2, bpm: song.bpm, total: total)
        if let h = song.harmony { voice(&out, h, .triangle, vol: 0.08, bpm: song.bpm, total: total) }
        if let d = song.drums {
            let eighth = Int(60 / song.bpm * rate / 2)
            var seed: UInt32 = 12345
            func noise() -> Float { seed = seed &* 1_103_515_245 &+ 12_345; return Float(Int32(bitPattern: seed >> 1) % 2000) / 2000 }
            let hits = Array(d)
            var step = 0
            while step * eighth < total {
                let c = hits[step % hits.count]
                let start = step * eighth
                let len = c == "k" ? 1800 : (c == "s" ? 2400 : 700)
                for i in 0..<len where start + i < total && c != "." {
                    let env = Float(exp(-Double(i) / Double(len) * 5))
                    let v: Float
                    switch c {
                    case "k": v = Float(sin(2 * .pi * Double(i) / rate * (120 - Double(i) * 0.03))) * 0.32
                    case "s": v = noise() * 0.12
                    default: v = noise() * 0.05
                    }
                    out[start + i] += v * env
                }
                step += 1
            }
        }
        let peak = max(0.001, out.map { abs($0) }.max() ?? 1)
        let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(total))!
        buf.frameLength = AVAudioFrameCount(total)
        let gain = min(1, 0.9 / peak)
        for i in 0..<total { buf.floatChannelData![0][i] = out[i] * gain }
        return buf
    }
}
