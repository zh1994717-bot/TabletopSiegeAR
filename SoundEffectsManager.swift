import Foundation
import AVFoundation

/// 零外部音频文件依赖的程序化未来军工音效引擎（基于 AVAudioEngine + 内存 PCM 预合成，低延迟 < 5ms）
/// 涵盖：进攻兵种武器音效、防守重机炮与抛壳叮当声、特斯拉高压电弧声、攻击点电磁震荡与多段爆炸轰鸣。
@MainActor
final class SoundEffectsManager {
    static let shared = SoundEffectsManager()

    enum Effect: CaseIterable {
        case placeBuilding
        case cannonLaunch
        case mbtRailgun
        case trooperEmRifle
        case vtolGatling
        case missileLaunch
        case defTurretAutocannon
        case shellCasingClink
        case teslaArcZap
        case emImpactHit
        case explosionLight
        case explosionHeavy
        case victory
        case defeat
    }

    var isEnabled: Bool = true

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var playerCursor: Int = 0
    private var buffers: [Effect: AVAudioPCMBuffer] = [:]
    private let sampleRate: Double = 44100.0
    private var isEngineReady: Bool = false
    private var lastTriggerTime: [Effect: TimeInterval] = [:]

    private init() {
        configureAudioSession()
        setupEngineAndSynthesizeAll()
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }

    private func setupEngineAndSynthesizeAll() {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return }

        // 10 声道并发播放器池，保证激烈团战时炮火、闪电、弹壳、爆炸叠加不截断
        for _ in 0..<10 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: format)
            players.append(node)
        }
        engine.mainMixerNode.outputVolume = 0.88

        // 预合成全部 14 种高精度科幻实战音效 PCM 缓冲
        buffers[.placeBuilding]       = synthPlaceBuilding(format: format)
        buffers[.cannonLaunch]        = synthCannonLaunch(format: format)
        buffers[.mbtRailgun]          = synthMbtRailgun(format: format)
        buffers[.trooperEmRifle]      = synthTrooperEmRifle(format: format)
        buffers[.vtolGatling]         = synthVtolGatling(format: format)
        buffers[.missileLaunch]       = synthMissileLaunch(format: format)
        buffers[.defTurretAutocannon] = synthDefTurretAutocannon(format: format)
        buffers[.shellCasingClink]    = synthShellCasingClink(format: format)
        buffers[.teslaArcZap]         = synthTeslaArcZap(format: format)
        buffers[.emImpactHit]         = synthEmImpactHit(format: format)
        buffers[.explosionLight]      = synthExplosion(format: format, heavy: false)
        buffers[.explosionHeavy]      = synthExplosion(format: format, heavy: true)
        buffers[.victory]             = synthFanfare(format: format, victory: true)
        buffers[.defeat]              = synthFanfare(format: format, victory: false)

        do {
            try engine.start()
            isEngineReady = true
        } catch {
            isEngineReady = false
        }
    }

    func play(_ effect: Effect, volume: Float = 1.0, minInterval: TimeInterval = 0.045) {
        guard isEnabled else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if let prev = lastTriggerTime[effect], now - prev < minInterval {
            return
        }
        lastTriggerTime[effect] = now

        if !engine.isRunning {
            try? engine.start()
            isEngineReady = engine.isRunning
        }
        guard isEngineReady, let buffer = buffers[effect], !players.isEmpty else { return }

        let node = players[playerCursor % players.count]
        playerCursor += 1
        node.stop()
        node.volume = min(1.0, max(0.05, volume))
        node.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        node.play()
    }

    /// 延迟播放（例如抛壳 0.30s 后落到桌面发出的金属叮当声）
    func playDelayed(_ effect: Effect, delaySeconds: Double, volume: Float = 0.65) {
        guard isEnabled else { return }
        Task { @MainActor [weak self] in
            let ns = UInt64(max(0.01, delaySeconds) * 1_000_000_000)
            try? await Task.sleep(nanoseconds: ns)
            self?.play(effect, volume: volume, minInterval: 0.07)
        }
    }

    // MARK: - 程序化波形合成器

    private func makeBuffer(format: AVAudioFormat, duration: Double, generator: (_ t: Double, _ progress: Double, _ sr: Double) -> Float) -> AVAudioPCMBuffer? {
        let frameCount = AVAudioFrameCount(max(64, Int(duration * sampleRate)))
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buf.frameLength = frameCount
        guard let ptr = buf.floatChannelData?[0] else { return nil }
        let total = Double(frameCount)
        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            let p = Double(i) / total
            let sample = generator(t, p, sampleRate)
            ptr[i] = max(-0.98, min(0.98, sample))
        }
        return buf
    }

    /// 1. 建筑落地液压锁止 + 全息提示音
    private func synthPlaceBuilding(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        var phase: Double = 0
        return makeBuffer(format: format, duration: 0.16) { t, p, sr in
            let freq = 420.0 + 480.0 * p
            phase += 2.0 * .pi * freq / sr
            let thud = sin(2.0 * .pi * 95.0 * t) * exp(-t * 28.0) * 0.45
            let chime = sin(phase) * exp(-t * 16.0) * 0.35
            return Float(thud + chime)
        }
    }

    /// 2. 进攻方高爆加农炮重型发射声（低频膛压冲击 + 硝烟爆裂）
    private func synthCannonLaunch(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        var phase: Double = 0
        var lpNoise: Double = 0
        return makeBuffer(format: format, duration: 0.34) { t, _, sr in
            let freq = 40.0 + 135.0 * exp(-t * 15.0)
            phase += 2.0 * .pi * freq / sr
            let white = Double.random(in: -1...1)
            lpNoise = lpNoise * 0.82 + white * 0.18
            let kick = sin(phase) * exp(-t * 9.5) * 0.72
            let blast = lpNoise * exp(-t * 11.0) * 0.55
            return Float(tanh((kick + blast) * 1.4))
        }
    }

    /// 3. MBT-X9 电磁轨道主炮（高频电磁加速啸叫 + 磁轨爆裂 + 低频动能冲击）
    private func synthMbtRailgun(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        var phaseA: Double = 0
        var phaseB: Double = 0
        return makeBuffer(format: format, duration: 0.28) { t, _, sr in
            let fA = 240.0 + 2100.0 * exp(-t * 22.0)
            let fB = 90.0 + 380.0 * exp(-t * 14.0)
            phaseA += 2.0 * .pi * fA / sr
            phaseB += 2.0 * .pi * fB / sr
            let fm = sin(phaseA + 2.4 * sin(2.0 * .pi * 160.0 * t)) * exp(-t * 14.0) * 0.48
            let punch = sin(phaseB) * exp(-t * 12.0) * 0.58
            let snap = Double.random(in: -1...1) * exp(-t * 42.0) * 0.45
            return Float(tanh((fm + punch + snap) * 1.3))
        }
    }

    /// 4. 重装电磁突击兵脉冲步枪（清脆高频磁能脉冲连射）
    private func synthTrooperEmRifle(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        var phase: Double = 0
        return makeBuffer(format: format, duration: 0.11) { t, _, sr in
            let freq = 260.0 + 980.0 * exp(-t * 36.0)
            phase += 2.0 * .pi * freq / sr
            let pulse = (sin(phase) > 0 ? 0.5 : -0.5) * exp(-t * 28.0) * 0.34
            let emRing = sin(2.0 * .pi * 1950.0 * t) * exp(-t * 34.0) * 0.22
            let click = Double.random(in: -1...1) * exp(-t * 65.0) * 0.28
            return Float(pulse + emRing + click)
        }
    }

    /// 5. VTOL-07 机头六管加特林重机枪（紧实高频金属击发感）
    private func synthVtolGatling(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        var phase: Double = 0
        return makeBuffer(format: format, duration: 0.095) { t, _, sr in
            let freq = 115.0 + 320.0 * exp(-t * 42.0)
            phase += 2.0 * .pi * freq / sr
            let bark = tanh(sin(phase) * 2.5) * exp(-t * 32.0) * 0.42
            let crack = Double.random(in: -1...1) * exp(-t * 50.0) * 0.32
            return Float(bark + crack)
        }
    }

    /// 6. VTOL-07 翼下 AGM 导弹点火呼啸声（尾焰喷射扫频噪声）
    private func synthMissileLaunch(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        var lp: Double = 0
        var prev: Double = 0
        return makeBuffer(format: format, duration: 0.36) { t, p, _ in
            let white = Double.random(in: -1...1)
            let alpha = 0.08 + 0.35 * sin(p * .pi)
            lp = lp * (1.0 - alpha) + white * alpha
            let hp = lp - prev * 0.72
            prev = lp
            let env = min(1.0, t / 0.03) * exp(-t * 5.2)
            let sub = sin(2.0 * .pi * (120.0 + 220.0 * p) * t) * env * 0.25
            return Float((hp * 1.4 + sub) * env)
        }
    }

    /// 7. DEF-01 双联重机炮塔轰鸣（双管重击 + 枪机金属撞击）
    private func synthDefTurretAutocannon(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        var phase: Double = 0
        var lp: Double = 0
        return makeBuffer(format: format, duration: 0.16) { t, _, sr in
            let f = 68.0 + 210.0 * exp(-t * 28.0)
            phase += 2.0 * .pi * f / sr
            lp = lp * 0.75 + Double.random(in: -1...1) * 0.25
            // 双连击包络（模拟左右双炮管微错开击发）
            let tap1 = exp(-t * 26.0)
            let tap2 = t > 0.038 ? exp(-(t - 0.038) * 32.0) * 0.78 : 0.0
            let env = min(1.0, tap1 + tap2)
            let body = tanh(sin(phase) * 2.2) * env * 0.52
            let mech = lp * env * 0.38
            return Float(body + mech)
        }
    }

    /// 8. 黄铜弹壳掉落在真实桌面上的清脆金属叮当声
    private func synthShellCasingClink(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        return makeBuffer(format: format, duration: 0.085) { t, _, _ in
            let env = exp(-t * 52.0)
            let ping = sin(2.0 * .pi * 4350.0 * t) * 0.24
                + sin(2.0 * .pi * 6480.0 * t) * 0.18
                + sin(2.0 * .pi * 8920.0 * t) * 0.10
            return Float(ping * env)
        }
    }

    /// 9. 特斯拉高压电弧塔劈击声（高压电流嗡鸣 + 锯齿闪电劈裂 + 静电爆裂）
    private func synthTeslaArcZap(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        var phase: Double = 0
        return makeBuffer(format: format, duration: 0.28) { t, _, sr in
            // 电流抖动 FM 调制模拟高压电弧拉弧劈啪感
            let jitter = sin(2.0 * .pi * 120.0 * t) * 420.0 + sin(2.0 * .pi * 310.0 * t) * 260.0
            let freq = max(140.0, 1450.0 * exp(-t * 6.5) + jitter)
            phase += 2.0 * .pi * freq / sr
            let arc = tanh(sin(phase) * 3.0) * exp(-t * 8.5) * 0.44
            let hum = sin(2.0 * .pi * 120.0 * t) * exp(-t * 6.0) * 0.22
            let crackleGate = (sin(2.0 * .pi * 48.0 * t) > 0.15) ? 1.0 : 0.25
            let crackle = Double.random(in: -1...1) * crackleGate * exp(-t * 10.5) * 0.36
            return Float(tanh((arc + hum + crackle) * 1.25))
        }
    }

    /// 10. 攻击落点电磁冲击 / 能量护盾受击共振声
    private func synthEmImpactHit(format: AVAudioFormat) -> AVAudioPCMBuffer? {
        var phase: Double = 0
        return makeBuffer(format: format, duration: 0.20) { t, _, sr in
            let freq = 620.0 + 1680.0 * exp(-t * 18.0)
            phase += 2.0 * .pi * freq / sr
            let mod = sin(2.0 * .pi * 92.0 * t) * 2.8
            let shimmer = sin(phase + mod) * exp(-t * 15.0) * 0.42
            let zapPop = Double.random(in: -1...1) * exp(-t * 36.0) * 0.38
            return Float(tanh((shimmer + zapPop) * 1.2))
        }
    }

    /// 11. 电影级多段爆炸轰鸣（次低频气浪冲击 + 低通碎石坍塌咆哮）
    private func synthExplosion(format: AVAudioFormat, heavy: Bool) -> AVAudioPCMBuffer? {
        var phase: Double = 0
        var lp: Double = 0
        let dur = heavy ? 0.72 : 0.48
        return makeBuffer(format: format, duration: dur) { t, _, sr in
            let startF = heavy ? 105.0 : 135.0
            let freq = 24.0 + startF * exp(-t * (heavy ? 7.5 : 10.5))
            phase += 2.0 * .pi * freq / sr
            let white = Double.random(in: -1...1)
            let cutoff = heavy ? 0.14 : 0.20
            lp = lp * (1.0 - cutoff) + white * cutoff
            let sub = sin(phase) * exp(-t * (heavy ? 4.2 : 6.2)) * (heavy ? 0.85 : 0.68)
            let roar = lp * exp(-t * (heavy ? 3.8 : 5.8)) * (heavy ? 0.92 : 0.72)
            let crack = white * exp(-t * 45.0) * 0.40
            return Float(tanh((sub + roar + crack) * 1.45))
        }
    }

    /// 12. 胜负结算和弦提示音
    private func synthFanfare(format: AVAudioFormat, victory: Bool) -> AVAudioPCMBuffer? {
        let notes: [(Double, Double, Double)] = victory
            ? [(0.0, 0.14, 523.25), (0.12, 0.14, 659.25), (0.24, 0.34, 783.99), (0.24, 0.34, 1046.5)]
            : [(0.0, 0.22, 293.66), (0.18, 0.38, 220.0), (0.18, 0.38, 146.83)]
        return makeBuffer(format: format, duration: 0.62) { t, _, _ in
            var mix: Double = 0
            for (start, len, freq) in notes {
                if t >= start && t <= start + len {
                    let lt = t - start
                    let env = min(1.0, lt / 0.015) * exp(-lt * 5.5)
                    mix += (sin(2.0 * .pi * freq * lt) * 0.7 + sin(4.0 * .pi * freq * lt) * 0.3) * env * 0.28
                }
            }
            return Float(mix)
        }
    }
}
