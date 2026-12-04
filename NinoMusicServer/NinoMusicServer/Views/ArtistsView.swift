//
//  ArtistsView.swift
//  NinoMusicServer
//
//  Created by Luiz Guilherme Machado on 03/09/25.
//

import SwiftUI

// MARK: - Artist View
struct ArtistsView: View {
    @ObservedObject var musicPlayerViewModel: MusicPlayerViewModel
    @ObservedObject var artistsViewModel: ArtistsViewModel
    @ObservedObject var musicsViewModel: MusicsViewModel
    @ObservedObject var libraryViewModel: LibraryViewModel
    
    @State var selection: UUID? = nil
    @State private var expandedArtists: Set<UUID> = []
    @State private var searchTerm = ""

    private var displayedArtistGroups: [(letter: String, nodes: [Node])] {
        guard !searchTerm.isEmpty else { return artistsViewModel.getGroupedNodes() }
        let matchingNodes = artistsViewModel.getNodes().compactMap { artistNode -> Node? in
            let matchingAlbums = (artistNode.children ?? []).compactMap { albumNode -> Node? in
                guard let album = albumNode.album else { return nil }
                let matches = artistNode.name.localizedCaseInsensitiveContains(searchTerm) ||
                    album.album.localizedCaseInsensitiveContains(searchTerm) ||
                    album.musics.contains { $0.musicTitle.localizedCaseInsensitiveContains(searchTerm) }
                return matches ? albumNode : nil
            }
            guard !matchingAlbums.isEmpty else { return nil }
            var filteredArtist = artistNode
            filteredArtist.children = matchingAlbums
            return filteredArtist
        }
        var groups: [(letter: String, nodes: [Node])] = []
        for node in matchingNodes {
            let letter = String(node.name.first ?? " ").uppercased()
            if let lastIndex = groups.indices.last, groups[lastIndex].letter == letter {
                groups[lastIndex].nodes.append(node)
            } else {
                groups.append((letter: letter, nodes: [node]))
            }
        }
        return groups
    }

    private var displayedArtistQueue: [Music] {
        var queue: [Music] = []
        for group in displayedArtistGroups {
            for artistNode in group.nodes {
                let artist = artistsViewModel.artists.first(where: { $0.artist == artistNode.name })
                for albumNode in artistNode.children ?? [] {
                    guard let album = albumNode.album else { continue }
                    queue.append(contentsOf: album.musics.map {
                        $0.asMusic(artist: artistNode.name,
                                   album: album.album,
                                   year: album.year,
                                   genre: artist?.genre ?? "")
                    })
                }
            }
        }
        return queue
    }
        
    var body: some View {
        List {
            ForEach(displayedArtistGroups, id: \.letter) { group in
                Section(header: Text(group.letter)
                    .font(.largeTitle)) {
                    ForEach(group.nodes) { node in
                        Button {
                            if expandedArtists.contains(node.id) {
                                expandedArtists.remove(node.id)
                            } else {
                                expandedArtists.insert(node.id)
                            }
                        } label: {
                            HStack {
                                Image(systemName: expandedArtists.contains(node.id) ? "chevron.down" : "chevron.right")
                                    .frame(width: 12)
                                Label(node.name, systemImage: "music.microphone")
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if expandedArtists.contains(node.id) {
                            let artist = artistsViewModel.artists.first(where: { $0.artist == node.name })
                            ForEach(node.children ?? []) { albumNode in
                                ArtistAlbumView(artistsViewModel: self.artistsViewModel,
                                                musicPlayerViewModel: self.musicPlayerViewModel,
                                                artistName: node.name,
                                                artistGenre: artist?.genre ?? "",
                                                artistQueue: displayedArtistQueue,
                                                node: albumNode)
                            }
                        }
                    }
                }
            }
        }
        .padding()
        .toolbar {
            ToolbarItem(placement: .navigation) {
                MusicPlayerView(musicsPlayerViewModel: musicPlayerViewModel, selection: $selection)
            }
            ToolbarItem(placement: .primaryAction) {
                PlaylistToolbarActions(musicsViewModel: musicsViewModel,
                                       libraryViewModel: libraryViewModel)
            }
        }
        .searchable(text: $searchTerm)
        .onAppear {
            if musicPlayerViewModel.originCurrentMusic == .artists,
               let activeID = musicPlayerViewModel.currentMusic?.idServer {
                selectActiveTrack(idServer: activeID)
            } else if musicPlayerViewModel.currentMusic == nil,
                      let candidate = displayedArtistQueue.first(where: { $0.id == artistsViewModel.idMusicSelected }) ?? displayedArtistQueue.first {
                musicPlayerViewModel.setPendingSelection(music: candidate,
                                                         queue: displayedArtistQueue,
                                                         origin: .artists)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("playerActiveTrackChanged"))) { notification in
            guard notification.userInfo?["origin"] as? MusicContentViewType == .artists,
                  let idServer = notification.userInfo?["idServer"] as? Int else { return }
            selectActiveTrack(idServer: idServer)
        }
    }

    private func selectActiveTrack(idServer: Int) {
        for artist in artistsViewModel.artists {
            for album in artist.albuns {
                guard let item = album.musics.first(where: { $0.idServer == idServer }) else { continue }
                expandedArtists.insert(artist.id)
                artistsViewModel.setIdSelection(selection: item.id)
                artistsViewModel.idMusicSelected = item.id
                return
            }
        }
    }
}

// MARK: - Artist Album View
struct ArtistAlbumView: View {
    @ObservedObject var artistsViewModel: ArtistsViewModel
    @ObservedObject var musicPlayerViewModel: MusicPlayerViewModel
    let artistName: String
    let artistGenre: String
    let artistQueue: [Music]

    var node: Node
    @State private var coverImage: NSImage?
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 8) {
                Image(nsImage: coverImage ?? NSImage())
                    .resizable()
                    .frame(width: 75, height: 75, alignment: .bottom)
                    .scaledToFit()
                    .aspectRatio(contentMode: .fit)
                    .border(.black)
                Text(verbatim: node.album?.album ?? "")
                    .font(.title3)
                Text(verbatim: String(node.album?.year ?? 0))
                    .font(.caption2)
            }
            .frame(maxWidth: 200, alignment: .leading)
            .padding()
            
            ArtistAlbumMusicView(artistsViewModel: self.artistsViewModel,
                                 musicPlayerViewModel: self.musicPlayerViewModel,
                                 artistName: artistName,
                                 artistGenre: artistGenre,
                                 album: node.album ?? .emptyAlbum,
                                 queue: artistQueue,
                                 musics: node.album?.musics ?? [ArtistMusic]())
        }
        .task(id: node.album?.musics.first?.filePath) {
            coverImage = nil
            guard let path = node.album?.musics.first?.filePath, !path.isEmpty else {
                return
            }
            let image = await withCheckedContinuation { (continuation: CheckedContinuation<NSImage?, Never>) in
                DispatchQueue.global(qos: .utility).async {
                    continuation.resume(returning: Id3TagUtils.getImageCover(path: path, maxPixelSize: 150))
                }
            }
            guard !Task.isCancelled else {
                return
            }
            coverImage = image
        }
    }
}

struct ArtistAlbumMusicView: View {
    @ObservedObject var artistsViewModel: ArtistsViewModel
    @ObservedObject var musicPlayerViewModel: MusicPlayerViewModel
    let artistName: String
    let artistGenre: String
    let album: ArtistAlbum
    let queue: [Music]
    var musics: [ArtistMusic]

    private func model(for item: ArtistMusic) -> Music {
        item.asMusic(artist: artistName, album: album.album, year: album.year, genre: artistGenre)
    }
    
    var body: some View {
            Table(musics, selection: $artistsViewModel.idMusicSelected) {
                TableColumn(LocalizedStringKey("text_favorite")) { music in
                    Button {
                        artistsViewModel.toggleFavorite(music: music)
                    } label: {
                        Image(systemName: music.isFavorite ? "star.fill" : "star")
                            .foregroundStyle(music.isFavorite ? Color.yellow : Color.secondary.opacity(0.3))
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .width(50)
                TableColumn("Reproduzir") { music in
                    Button(String(), systemImage: "play.fill") {
                        musicPlayerViewModel.startPlayback(music: model(for: music),
                                                           queue: queue,
                                                           origin: .artists)
                    }
                    .buttonStyle(.borderless)
                    .help("Reproduzir música")
                }
                .width(50)
                TableColumn(LocalizedStringKey("text_track")) { music in
                    Text("\(music.track)")
                }
                .width(40)
                .alignment(.trailing)
                TableColumn(LocalizedStringKey("text_title"), value: \.musicTitle)
                TableColumn(LocalizedStringKey("text_duration")) { music in
                    Text(String().secondsToTime(seconds: music.duration))
                }
                .width(100)
                TableColumn(LocalizedStringKey("text_lyric")){ music in
                    if music.hasLyric {
                        Image(systemName: "music.note.tv")
                    }
                }
                .width(40)
                TableColumn(LocalizedStringKey("text_last_update")) { music in
                    Text(music.lastUpdate.formatted(date: .numeric, time: .shortened))
                }
                .width(120)
                TableColumn(LocalizedStringKey("text_last_execution")) { music in
                    // LastExecution is stored as -1 when the music was never played
                    if music.lastExecution.timeIntervalSince1970 >= 0 {
                        Text(music.lastExecution.formatted(date: .numeric, time: .shortened))
                    }
                }
                .width(120)
                TableColumn(LocalizedStringKey("text_count_execution")) { music in
                    Text("\(music.countExecution)")
                }
                .width(65)
                .alignment(.trailing)
            }
            .onChange(of: artistsViewModel.idMusicSelected) { _, selectedID in
                guard let selectedID, let selectedMusic = musics.first(where: { $0.id == selectedID }) else { return }
                musicPlayerViewModel.setPendingSelection(music: model(for: selectedMusic),
                                                         queue: queue,
                                                         origin: .artists)
            }
            .onTapGesture(count: 2) {
                guard let selectedID = artistsViewModel.idMusicSelected,
                      let selectedMusic = musics.first(where: { $0.id == selectedID }) else { return }
                musicPlayerViewModel.startPlayback(music: model(for: selectedMusic),
                                                   queue: queue,
                                                   origin: .artists)
            }
            .frame(height: min(420, max(180, CGFloat(musics.count) * 28 + 36)))
    }
}

private extension ArtistMusic {
    func asMusic(artist: String, album: String, year: Int, genre: String) -> Music {
        Music(id: id,
              seq: seq,
              idServer: idServer,
              artist: artist,
              album: album,
              year: year,
              track: track,
              musicTitle: musicTitle,
              genre: genre,
              duration: duration,
              filePath: filePath,
              hasLyric: hasLyric,
              isFavorite: isFavorite,
              lastUpdate: lastUpdate,
              lastExecution: lastExecution,
              countExecution: countExecution)
    }
}
