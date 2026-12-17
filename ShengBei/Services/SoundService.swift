import Foundation
import AVFoundation

/// 程序内合成的轻柔提示音（不需要外部音频文件，也不申请麦克风权限）。
/// 音量刻意压得很低，并受设置里的「音效」开关控制。
@MainActor
final class SoundService {
    private var cupPlayer: AVAudioPlayer?
    private var resultPlayer: AVAudioPlayer?

    init() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)

        cupPlayer = Self.makePlayer(frequency: 392, duration: 0.28, volume: 0.14)
        resultPlayer = Self.makePlayer(frequency: 587.33, duration: 0.65, volume: 0.16)
    }

    /// 某一掷落定。
    func playCupSettled(enabled: Bool) {
        guard enabled else { return }
        cupPlayer?.currentTime = 0
        cupPlayer?.play()
    }

    /// 最终结果揭晓。
    func playResult(enabled: Bool) {
        guard enabled else { return }
        resultPlayer?.currentTime = 0
        resultPlayer?.play()
    }

    // MARK: - 合成

    private static func makePlayer(frequency: Double, duration: Double, volume: Float) -> AVAudioPlayer? {
        let data = makeTone(frequency: frequency, duration: duration)
        guard let player = try? AVAudioPlayer(data: data) else { return nil }
        player.volume = volume
        player.prepareToPlay()
        return player
    }

    /// 生成 16-bit 单声道 PCM WAV 数据：带泛音的衰减正弦波，听感接近很轻的木鱼 / 磬。
    private static func makeTone(frequency: Double, duration: Double) -> Data {
        let sampleRate = 44_100.0
        let frameCount = Int(sampleRate * duration)
        var samples = [Int16]()
        samples.reserveCapacity(frameCount)

        for index in 0..<frameCount {
            let t = Double(index) / sampleRate
            let attack = min(1.0, t / 0.012)
            let decay = exp(-t * 8.5)
            let fundamental = sin(2 * .pi * frequency * t)
            let second = 0.28 * sin(2 * .pi * frequency * 2 * t) * exp(-t * 16)
            let third = 0.08 * sin(2 * .pi * frequency * 3 * t) * exp(-t * 24)
            let value = max(-1.0, min(1.0, (fundamental + second + third) * attack * decay * 0.6))
            samples.append(Int16(value * 32_767))
        }

        var data = Data()
        let dataSize = UInt32(frameCount * 2)
        data.append(contentsOf: Array("RIFF".utf8))
        appendLittleEndian(UInt32(36 + dataSize), to: &data)
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8))
        appendLittleEndian(UInt32(16), to: &data)
        appendLittleEndian(UInt16(1), to: &data) // PCM
        appendLittleEndian(UInt16(1), to: &data) // 单声道
        appendLittleEndian(UInt32(sampleRate), to: &data)
        appendLittleEndian(UInt32(sampleRate) * 2, to: &data)
        appendLittleEndian(UInt16(2), to: &data)
        appendLittleEndian(UInt16(16), to: &data)
        data.append(contentsOf: Array("data".utf8))
        appendLittleEndian(dataSize, to: &data)

        samples.withUnsafeBufferPointer { buffer in
            guard let base = buffer.baseAddress else { return }
            base.withMemoryRebound(to: UInt8.self, capacity: buffer.count * 2) { bytes in
                data.append(bytes, count: buffer.count * 2)
            }
        }
        return data
    }

    private static func appendLittleEndian<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { raw in
            data.append(contentsOf: raw)
        }
    }
}
