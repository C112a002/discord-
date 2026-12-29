import AVFoundation
import UIKit

final class IdleAudio {
    static let shared = IdleAudio()
    private var player: AVAudioPlayer?
    private var bgTask: UIBackgroundTaskIdentifier = .invalid
    private var timer: Timer?

    func start() {
        guard player == nil else { return }
        let ses = AVAudioSession.sharedInstance()
        try? ses.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? ses.setActive(true)
        if let p = try? AVAudioPlayer(data: IdleAudio.wav(seconds: 20)) {
            p.numberOfLoops = -1
            p.volume = 0.02
            p.play()
            player = p
        }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in self?.refresh() }
    }

    func refresh() {
        guard player != nil else { return }
        let app = UIApplication.shared
        if bgTask != .invalid { app.endBackgroundTask(bgTask); bgTask = .invalid }
        bgTask = app.beginBackgroundTask(withName: "bulkops.idle") { [weak self] in
            guard let self = self else { return }
            if self.bgTask != .invalid {
                UIApplication.shared.endBackgroundTask(self.bgTask)
                self.bgTask = .invalid
            }
        }
    }

    func stop() {
        timer?.invalidate(); timer = nil
        player?.stop(); player = nil
        if bgTask != .invalid { UIApplication.shared.endBackgroundTask(bgTask); bgTask = .invalid }
        try? AVAudioSession.sharedInstance().setActive(false)
    }

    static func wav(seconds: Int = 20, rate: Int = 8000) -> Data {
        let n = seconds * rate
        let bytes = n * 2
        var d = Data()
        func a(_ s: String) { d.append(s.data(using: .ascii)!) }
        func u32(_ v: UInt32) { var x = v.littleEndian; withUnsafeBytes(of: &x) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { var x = v.littleEndian; withUnsafeBytes(of: &x) { d.append(contentsOf: $0) } }
        a("RIFF"); u32(UInt32(36 + bytes)); a("WAVE")
        a("fmt "); u32(16); u16(1); u16(1); u32(UInt32(rate)); u32(UInt32(rate * 2)); u16(2); u16(16)
        a("data"); u32(UInt32(bytes))
        d.append(Data(count: bytes))
        return d
    }
}
