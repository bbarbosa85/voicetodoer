import AVFoundation
import AppKit
import Foundation

/// Plays subtle sound effects for task actions using preloaded AVAudioPlayer instances.
@MainActor
enum SoundEffectService {
    private static var completedPlayer: AVAudioPlayer?
    private static var toDoingPlayer: AVAudioPlayer?
    private static var movedPlayer: AVAudioPlayer?
    private static var deletedPlayer: AVAudioPlayer?
    private static var isPreloaded = false

    static func preload() {
        guard !isPreloaded else { return }
        isPreloaded = true

        completedPlayer = makePlayer(name: "task-completed", ext: "mp3")
        toDoingPlayer = makePlayer(name: "task-to-doing", ext: "wav")
        movedPlayer = makePlayer(name: "task-moved", ext: "wav")

        let trashSoundPath = "/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/dock/drag to trash.aif"
        if FileManager.default.fileExists(atPath: trashSoundPath) {
            deletedPlayer = try? AVAudioPlayer(contentsOf: URL(fileURLWithPath: trashSoundPath))
            deletedPlayer?.prepareToPlay()
        }
    }

    static func playTaskCompleted() {
        preload()
        if let completedPlayer {
            play(completedPlayer)
        } else {
            NSSound(named: NSSound.Name("Glass"))?.play()
        }
    }

    static func playTaskToDoing() {
        preload()
        if let toDoingPlayer {
            play(toDoingPlayer)
        }
    }

    static func playTaskMoved() {
        preload()
        if let movedPlayer {
            play(movedPlayer)
        }
    }

    static func playTaskDeleted() {
        preload()
        if let deletedPlayer {
            play(deletedPlayer)
        } else {
            NSSound(named: NSSound.Name("Funk"))?.play()
        }
    }

    private static func makePlayer(name: String, ext: String) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Sounds"),
              let player = try? AVAudioPlayer(contentsOf: url) else {
            return nil
        }
        player.prepareToPlay()
        return player
    }

    private static func play(_ player: AVAudioPlayer) {
        player.stop()
        player.currentTime = 0
        player.play()
    }
}
