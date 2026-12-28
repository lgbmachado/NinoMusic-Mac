//
//  MusicPlayerViewModel.swift
//  NinoMusicServer
//
//  Created by Luiz Guilherme Machado on 05/09/25.
//

import Foundation
import AVFAudio
import AppKit

enum NavigationKind {
    case next
    case previus
}

class MusicPlayerViewModel: NSObject, ObservableObject {
    @Published var currentMusic: Music?
    @Published var pendingMusic: Music?
    @Published var originCurrentMusic: MusicContentViewType?
    @Published var isPlaying = false
    @Published var duration: Double = 0
    @Published var position: Double = 0
    @Published var timeDuration = "00:00"
    @Published var timePosition = "00:00"
    @Published var visualizerSamples = Array(repeating: Float.zero, count: 64)

    private var player: AVAudioPlayer?
    private var playbackQueue: [Music] = []
    private var activeQueueIndex: Int?
    private var progressTimer: Timer?
    private let helper = DbHelper(path: DbConstants.databasePath)

    override init() {
        super.init()
    }

    func setPendingSelection(music: Music, queue: [Music], origin: MusicContentViewType) {
        pendingMusic = music
        // Queue context from browsing is only adopted when playback has not started.
        if currentMusic == nil {
            playbackQueue = queue
            activeQueueIndex = queue.firstIndex(where: { $0.idServer == music.idServer })
            originCurrentMusic = origin
        }
    }

    // Used by the tag editor after saving changes to the active file.
    func setMusicSelected(music: Music) {
        if currentMusic?.idServer == music.idServer {
            currentMusic = music
            if let activeQueueIndex, playbackQueue.indices.contains(activeQueueIndex) {
                playbackQueue[activeQueueIndex] = music
            }
        } else {
            pendingMusic = music
        }
    }

    func startPlayback(music: Music, queue: [Music], origin: MusicContentViewType) {
        playbackQueue = queue
        activeQueueIndex = queue.firstIndex(where: { $0.idServer == music.idServer })
        originCurrentMusic = origin
        play(music: music)
    }

    func togglePlayback() {
        if isPlaying {
            pause()
        } else if let currentMusic {
            if let player, player.duration > 0 {
                resume()
            } else {
                play(music: currentMusic)
            }
        } else if let pendingMusic {
            let queue = playbackQueue.isEmpty ? [pendingMusic] : playbackQueue
            startPlayback(music: pendingMusic, queue: queue, origin: originCurrentMusic ?? .musics)
        }
    }

    func play() {
        togglePlayback()
    }

    func playNext() {
        moveInQueue(by: 1)
    }

    func playPrevious() {
        moveInQueue(by: -1)
    }

    private func moveInQueue(by offset: Int) {
        guard currentMusic != nil else {
            if let pendingMusic {
                let queue = playbackQueue.isEmpty ? [pendingMusic] : playbackQueue
                startPlayback(music: pendingMusic, queue: queue, origin: originCurrentMusic ?? .musics)
            }
            return
        }
        guard let activeQueueIndex else {
            return
        }
        let nextIndex = activeQueueIndex + offset
        guard playbackQueue.indices.contains(nextIndex) else { return }
        self.activeQueueIndex = nextIndex
        play(music: playbackQueue[nextIndex])
    }

    private func play(music: Music) {
        let url: URL
        if let parsedURL = URL(string: music.filePath), parsedURL.isFileURL {
            url = parsedURL
        } else {
            url = URL(fileURLWithPath: music.filePath.removingPercentEncoding ?? music.filePath)
        }
        do {
            let newPlayer = try AVAudioPlayer(contentsOf: url)
            newPlayer.delegate = self
            newPlayer.prepareToPlay()
            newPlayer.isMeteringEnabled = true
            progressTimer?.invalidate()
            player?.stop()
            currentMusic = music
            player = newPlayer
            duration = newPlayer.duration
            position = 0
            timeDuration = String().secondsToTime(seconds: Int(duration))
            timePosition = "00:00"
            visualizerSamples = Array(repeating: 0, count: 64)
            isPlaying = newPlayer.play()
            NotificationCenter.default.post(name: Notification.Name("playerActiveTrackChanged"),
                                            object: nil,
                                            userInfo: ["idServer": music.idServer,
                                                       "origin": originCurrentMusic as Any])
            if isPlaying {
                registerExecution()
                startProgressTimer()
            }
        } catch {
            isPlaying = player?.isPlaying ?? false
            print(error.localizedDescription)
        }
    }

    func pause() {
        player?.pause()
        isPlaying = false
        progressTimer?.invalidate()
    }

    func resume() {
        guard let player else { return }
        if player.currentTime >= player.duration { player.currentTime = 0 }
        isPlaying = player.play()
        if isPlaying { startProgressTimer() }
    }

    func stop() {
        progressTimer?.invalidate()
        player?.stop()
        player = nil
        isPlaying = false
        currentMusic = nil
        duration = 0
        position = 0
        timeDuration = "00:00"
        timePosition = "00:00"
        visualizerSamples = Array(repeating: 0, count: 64)
        activeQueueIndex = nil
    }

    func setMusicPosition(newPosition: Double) {
        guard let player else { return }
        player.currentTime = newPosition
        position = player.currentTime
        timePosition = String().secondsToTime(seconds: Int(position))
    }

    func getImageCover() -> NSImage? {
        Id3TagUtils.getImageCover(path: currentMusic?.filePath ?? "")
    }

    func getLyrics() -> String? {
        Id3TagUtils.getLyrics(path: currentMusic?.filePath ?? "")
    }

    private func startProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] timer in
            guard let self, let player = self.player else {
                timer.invalidate()
                return
            }
            player.updateMeters()
            self.position = player.currentTime
            self.timePosition = String().secondsToTime(seconds: Int(self.position))
            let decibels = player.averagePower(forChannel: 0)
            let level = decibels <= -60 ? Float.zero : min(1, max(0, (decibels + 60) / 60))
            self.visualizerSamples = Array(self.visualizerSamples.dropFirst()) + [level]
        }
    }

    private func registerExecution() {
        guard let idServer = currentMusic?.idServer, idServer > 0 else { return }
        let now = Int(Date().timeIntervalSince1970)
        let update = """
            UPDATE \(DbConstants.TableMusic.tableName)
            SET \(DbConstants.TableMusic.colLastExecution) = \(now),
                \(DbConstants.TableMusic.colCountExecution) = \(DbConstants.TableMusic.colCountExecution) + 1
            WHERE \(DbConstants.TableMusic.colMusicId) = \(idServer)
            """
        guard helper?.executeQuery(query: update) == true else { return }

        let select = """
            SELECT \(DbConstants.TableMusic.colCountExecution)
            FROM \(DbConstants.TableMusic.tableName)
            WHERE \(DbConstants.TableMusic.colMusicId) = \(idServer)
            """
        let count = (try? helper?.sql(query: select))?.first?[DbConstants.TableMusic.colCountExecution] as? Int
            ?? (currentMusic?.countExecution ?? 0) + 1
        let lastExecution = Date(timeIntervalSince1970: TimeInterval(now))
        currentMusic?.lastExecution = lastExecution
        currentMusic?.countExecution = count
        NotificationCenter.default.post(name: Notification.Name("musicExecuted"), object: nil,
                                        userInfo: ["idServer": idServer,
                                                   "lastExecution": lastExecution,
                                                   "countExecution": count])
    }
}

extension MusicPlayerViewModel: AVAudioPlayerDelegate {
    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        guard flag else { return }
        isPlaying = false
        if let activeQueueIndex, playbackQueue.indices.contains(activeQueueIndex + 1) {
            self.activeQueueIndex = activeQueueIndex + 1
            play(music: playbackQueue[activeQueueIndex + 1])
        } else {
            position = duration
            timePosition = timeDuration
            progressTimer?.invalidate()
        }
    }
}
