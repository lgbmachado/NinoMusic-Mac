//
//  DownloadViewModel.swift
//  NinoMusicServer
//
//  Created by Luiz Guilherme Baptista Machado on 14/09/26.
//


import SwiftUI

struct DownloadedAudio: Identifiable {
    let id = UUID()
    let url: URL
    let size: Int64
    let bitrate: String
    let channels: String
}

class DownloadViewModel: ObservableObject {
    @Published var videos: [YouTubeItem] = []
    @Published var isLoading = false
    @Published var errorMessage: String? = nil
    @Published var downloadingVideoID: String?
    @Published var downloadMessage: String?
    @Published var downloadedAudio: DownloadedAudio?
    @Published var downloadDirectory: URL {
        didSet {
            UserDefaults.standard.set(downloadDirectory.path, forKey: "DownloadDirectory")
        }
    }
    
    private let apiKey = "AIzaSyAacul_yhlXIduptZzUrVSPBSWfYYTDEUk"
    
    init() {
        let savedDirectory = UserDefaults.standard.string(forKey: "DownloadDirectory")
        if let savedDirectory, !savedDirectory.isEmpty {
            self.downloadDirectory = Self.validatedDirectory(from: URL(fileURLWithPath: savedDirectory, isDirectory: true))
        } else {
            self.downloadDirectory = Self.defaultDownloadDirectory()
        }
    }
    
    func updateDownloadDirectory(_ url: URL) {
        self.downloadDirectory = Self.validatedDirectory(from: url)
    }
    
    private static func defaultDownloadDirectory() -> URL {
        if let downloadsDirectory = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first {
            return downloadsDirectory.appendingPathComponent("NinoMusic", isDirectory: true)
        }
        
        if let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            return documentsDirectory.appendingPathComponent("NinoMusic", isDirectory: true)
        }
        
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads/NinoMusic", isDirectory: true)
    }
    
    private static func validatedDirectory(from url: URL) -> URL {
        let directory = url.standardizedFileURL
        var isDirectory: ObjCBool = false

        if FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory), isDirectory.boolValue {
            if FileManager.default.isWritableFile(atPath: directory.path) {
                return directory
            }
        }

        let fallback = defaultDownloadDirectory()
        do {
            try FileManager.default.createDirectory(at: fallback, withIntermediateDirectories: true)
        } catch {
            return directory
        }

        return fallback
    }
    
    func searchVideos(query: String) async {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        guard let encodedQuery = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return }
        
        let urlString = "https://www.googleapis.com/youtube/v3/search?part=snippet&q=\(encodedQuery)&type=video&videoCategoryId=10&maxResults=20&key=\(apiKey)"
        
        guard let url = URL(string: urlString) else { return }
        
        isLoading = true
        errorMessage = nil
        
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            let decoder = JSONDecoder()

            if let httpResponse = response as? HTTPURLResponse, !(200...299).contains(httpResponse.statusCode) {
                if let errorResponse = try? decoder.decode(YouTubeErrorResponse.self, from: data) {
                    self.errorMessage = "Erro ao buscar vídeos: \(errorResponse.error.message)"
                } else {
                    self.errorMessage = "Erro ao buscar vídeos: código HTTP \(httpResponse.statusCode)."
                }
                self.videos = []
                isLoading = false
                return
            }

            let searchResponse = try decoder.decode(YouTubeSearchResponse.self, from: data)
            self.videos = searchResponse.items
        } catch {
            self.errorMessage = "Erro ao buscar vídeos: \(error.localizedDescription)"
            print(error)
        }
        
        isLoading = false
    }

        func downloadMP3(for video: YouTubeItem) {
            guard downloadingVideoID == nil else { return }

            downloadingVideoID = video.id
            downloadMessage = nil
            downloadedAudio = nil

            let outputDirectory: URL
            let ytDlpExecutableURL: URL
            do {
                outputDirectory = try writableDownloadDirectory()
                ytDlpExecutableURL = try ytDlpURL()
            } catch {
                downloadingVideoID = nil
                downloadMessage = error.localizedDescription
                return
            }

            let videoID = video.id
            Task.detached { [weak self] in
                do {
                    let process = Process()
                    process.executableURL = ytDlpExecutableURL
                    process.arguments = [
                        "--no-playlist",
                        "--extract-audio",
                        "--audio-format", "mp3",
                        "--audio-quality", "0",
                        "--output", outputDirectory.appendingPathComponent("%(title)s.%(ext)s").path,
                        "--print", "after_move:filepath",
                        "https://www.youtube.com/watch?v=\(videoID)"
                    ]
                    process.environment = [
                        "PATH": "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
                    ]

                    let errorPipe = Pipe()
                    let outputPipe = Pipe()
                    process.standardError = errorPipe
                    process.standardOutput = outputPipe
                    try process.run()
                    process.waitUntilExit()

                    guard process.terminationStatus == 0 else {
                        let errorData = errorPipe.fileHandleForReading.readDataToEndOfFile()
                        let details = String(data: errorData, encoding: .utf8)?
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        throw DownloadError.processFailed(details ?? "O yt-dlp terminou com erro.")
                    }

                    let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
                    guard let output = String(data: outputData, encoding: .utf8),
                          let filePath = output.split(whereSeparator: \.isNewline).last.map(String.init) else {
                        throw DownloadError.processFailed("O yt-dlp não informou o caminho do arquivo criado.")
                    }
                    let fileURL = URL(fileURLWithPath: filePath.trimmingCharacters(in: .whitespacesAndNewlines))
                    let audioInfo = Self.audioInfo(for: fileURL)
                    let fileSize = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
                    let result = DownloadedAudio(url: fileURL, size: fileSize, bitrate: audioInfo.bitrate, channels: audioInfo.channels)

                    await MainActor.run {
                        self?.downloadingVideoID = nil
                        self?.downloadedAudio = result
                    }
                } catch {
                    await MainActor.run {
                        self?.downloadingVideoID = nil
                        self?.downloadMessage = error.localizedDescription
                    }
                }
            }
        }

        func confirmDownloadedAudio() {
            downloadedAudio = nil
        }

        func deleteDownloadedAudio() {
            guard let audio = downloadedAudio else { return }
            do {
                try FileManager.default.removeItem(at: audio.url)
                downloadedAudio = nil
            } catch {
                downloadMessage = "Não foi possível excluir o arquivo: \(error.localizedDescription)"
                downloadedAudio = nil
            }
        }

        private static func audioInfo(for fileURL: URL) -> (bitrate: String, channels: String) {
            guard let path = ["/opt/homebrew/bin/ffprobe", "/usr/local/bin/ffprobe", "/usr/bin/ffprobe"]
                .first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
                return ("Indisponível", "Indisponível")
            }
            let probe = Process()
            probe.executableURL = URL(fileURLWithPath: path)
            probe.arguments = ["-v", "error", "-select_streams", "a:0", "-show_entries", "stream=bit_rate,channels", "-of", "default=noprint_wrappers=1", fileURL.path]
            probe.environment = ["PATH": "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"]
            let pipe = Pipe()
            probe.standardOutput = pipe
            probe.standardError = Pipe()
            do {
                try probe.run()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                probe.waitUntilExit()
                guard probe.terminationStatus == 0, let output = String(data: data, encoding: .utf8) else {
                    return ("Indisponível", "Indisponível")
                }
                let values = Dictionary(uniqueKeysWithValues: output.split(whereSeparator: \.isNewline).compactMap { line -> (String, String)? in
                    let parts = line.split(separator: "=", maxSplits: 1).map(String.init)
                    guard parts.count == 2 else { return nil }
                    return (parts[0], parts[1])
                })
                let bitrate = Int(values["bit_rate"] ?? "").map { "\(Int((Double($0) / 1000).rounded())) kbps" } ?? "Indisponível"
                let channels = Int(values["channels"] ?? "").map { $0 == 2 ? "Estéreo (2 canais)" : "Mono (\($0) canal(is))" } ?? "Indisponível"
                return (bitrate, channels)
            } catch {
                return ("Indisponível", "Indisponível")
            }
        }

        private func writableDownloadDirectory() throws -> URL {
            let directory = DownloadViewModel.validatedDirectory(from: downloadDirectory)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

            guard FileManager.default.isWritableFile(atPath: directory.path) else {
                throw DownloadError.destinationReadOnly(directory.path)
            }

            return directory
        }

        private func ytDlpURL() throws -> URL {
            let candidates = [
                "/opt/homebrew/bin/yt-dlp",
                "/usr/local/bin/yt-dlp",
                "/usr/bin/yt-dlp"
            ]

            if let executablePath = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
                return URL(fileURLWithPath: executablePath)
            }

            throw DownloadError.missingYTDLP
        }

        private enum DownloadError: LocalizedError {
            case missingDirectory
            case missingYTDLP
            case processFailed(String)
            case destinationReadOnly(String)

            var errorDescription: String? {
                switch self {
                case .missingDirectory:
                    return "Não foi possível localizar a pasta Documents."
                case .missingYTDLP:
                    return "yt-dlp não foi encontrado. Instale yt-dlp e FFmpeg para baixar MP3."
                case .processFailed(let details):
                    return "Falha ao baixar o MP3.\n\(details)"
                case .destinationReadOnly(let path):
                    return "O diretório de destino não é gravável: \(path). Escolha outra pasta de download."
                }
            }
        }

}
