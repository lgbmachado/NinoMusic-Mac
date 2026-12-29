import SwiftUI

struct HomeView: View {
    @ObservedObject var musicPlayerViewModel: MusicPlayerViewModel
    @ObservedObject var musicsViewModel: MusicsViewModel
    @Binding var selection: ItemMenu

    private var recentlyAdded: [Music] {
        Array(musicsViewModel.musics.sorted { $0.lastUpdate > $1.lastUpdate }.prefix(8))
    }

    private var mostPlayed: [Music] {
        Array(musicsViewModel.musics
            .filter { $0.countExecution > 0 }
            .sorted { $0.countExecution > $1.countExecution }
            .prefix(8))
    }

    private var favorites: [Music] {
        Array(musicsViewModel.musics
            .filter(\.isFavorite)
            .sorted { $0.musicTitle.localizedCaseInsensitiveCompare($1.musicTitle) == .orderedAscending }
            .prefix(8))
    }

    private let shaderNames = ["Circuit Tunnel"] + (1...10).map { String(format: "ShaderToy %02d", $0) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Início")
                        .font(.largeTitle.bold())
                    Text("Novidades, favoritas e as músicas mais tocadas da sua biblioteca.")
                        .foregroundStyle(.secondary)
                }

                musicSection("Novidades", subtitle: "Adicionadas recentemente", items: recentlyAdded)
                musicSection("As mais tocadas", subtitle: "Execuções no app, no Web App e via UPnP", items: mostPlayed)
                musicSection("Músicas preferidas", subtitle: "Suas favoritas", items: favorites)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Efeitos ShaderToys disponíveis")
                        .font(.title2.bold())
                    Text("Escolha um efeito na janela de animação do player.")
                        .foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 12)], spacing: 12) {
                        ForEach(shaderNames, id: \.self) { name in
                            Label(name, systemImage: "sparkles.tv")
                                .font(.body.weight(.medium))
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.secondary.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
            }
            .padding(.leading, 28)
            .padding(.trailing, 8)
            .padding(.vertical, 28)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    @ViewBuilder
    private func musicSection(_ title: String, subtitle: String, items: [Music]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.title2.bold())
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Ver músicas") { selection = .musics }
                    .buttonStyle(.link)
            }

            if items.isEmpty {
                ContentUnavailableView(title, systemImage: "music.note", description: Text("Ainda não há músicas nesta seção."))
                    .frame(height: 100)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 12) {
                        ForEach(items) { music in
                            HomeMusicCard(music: music,
                                          showsExecutionCount: title == "As mais tocadas",
                                          onPlay: {
                                musicPlayerViewModel.startPlayback(music: music,
                                                                   queue: musicsViewModel.musics,
                                                                   origin: .musics)
                            })
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
    }
}


private struct HomeMusicCard: View {
    let music: Music
    let showsExecutionCount: Bool
    let onPlay: () -> Void

    @State private var coverImage: NSImage?

    var body: some View {
        Button(action: onPlay) {
            HStack(spacing: 12) {
                Group {
                    if let coverImage {
                        Image(nsImage: coverImage)
                            .resizable()
                            .scaledToFill()
                    } else {
                        ZStack {
                            Color.secondary.opacity(0.12)
                            Image(systemName: "music.note")
                                .font(.title2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(width: 78, height: 78)
                .clipShape(RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: "play.fill")
                            .font(.caption)
                            .foregroundStyle(.tint)
                        Spacer(minLength: 4)
                        if showsExecutionCount {
                            Label("\(music.countExecution)", systemImage: "headphones")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        } else if music.isFavorite {
                            Image(systemName: "star.fill")
                                .font(.caption2)
                                .foregroundStyle(.yellow)
                        }
                    }
                    Text(music.musicTitle.isEmpty ? "Sem título" : music.musicTitle)
                        .font(.headline)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(music.artist.isEmpty ? "Artista desconhecido" : music.artist)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(10)
            .frame(width: 285, height: 100)
            .background(Color.secondary.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .help("Tocar \(music.musicTitle)")
        .task(id: music.filePath) {
            coverImage = nil
            let path = music.filePath
            let image = await withCheckedContinuation { (continuation: CheckedContinuation<NSImage?, Never>) in
                DispatchQueue.global(qos: .utility).async {
                    continuation.resume(returning: Id3TagUtils.getImageCover(path: path, maxPixelSize: 160))
                }
            }
            guard !Task.isCancelled else { return }
            coverImage = image
        }
    }
}
