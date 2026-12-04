import AppKit

@MainActor
protocol SoundPlaying {
    func playNotification()
}

@MainActor
final class SystemSoundPlayer: SoundPlaying {
    private let soundName: NSSound.Name

    init(soundName: NSSound.Name = NSSound.Name("Glass")) {
        self.soundName = soundName
    }

    func playNotification() {
        if let sound = NSSound(named: soundName) {
            sound.volume = 0.45
            sound.stop()
            sound.play()
        } else {
            NSSound.beep()
        }
    }
}
