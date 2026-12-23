import AVFoundation
import AppKit
import Foundation

/// Plays subtle sound effects for task actions using AVAudioPlayer.
@MainActor
enum SoundEffectService {
    private static var activePlayer: AVAudioPlayer?
    private static var fallbackSound: NSSound?

    static func playTaskCompleted() {
        if let url = Bundle.main.url(forResource: "task-completed", withExtension: "mp3", subdirectory: "Sounds") {
            play(url: url)
            return
        }
        playSystemSound(named: "Glass")
    }

    static func playTaskToDoing() {
        if let url = Bundle.main.url(forResource: "task-to-doing", withExtension: "wav", subdirectory: "Sounds") {
            play(url: url)
        }
    }

    static func playTaskMoved() {
        if let url = Bundle.main.url(forResource: "task-moved", withExtension: "wav", subdirectory: "Sounds") {
            play(url: url)
        }
    }

    static func playTaskDeleted() {
        let trashSoundPath = "/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/dock/drag to trash.aif"
        if FileManager.default.fileExists(atPath: trashSoundPath) {
            play(url: URL(fileURLWithPath: trashSoundPath))
        } else {
            playSystemSound(named: "Funk")
        }
    }

    private static func play(url: URL) {
        activePlayer?.stop()
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.prepareToPlay()
            player.play()
            activePlayer = player
        } catch {
            // Fallback to NSSound if AVAudioPlayer fails
            fallbackSound?.stop()
            if let sound = NSSound(contentsOf: url, byReference: false) {
                fallbackSound = sound
                sound.play()
            }
        }
    }

    private static func playSystemSound(named name: String) {
        fallbackSound?.stop()
        guard let sound = NSSound(named: NSSound.Name(name)) else { return }
        fallbackSound = sound
        sound.play()
    }
}
