//
//  AlbunsView.swift
//  NinoMusicServer
//
//  Created by Luiz Guilherme Machado on 01/04/25.
//

import SwiftUI

struct AlbunsView: View {
    @ObservedObject var musicPlayerViewModel: MusicPlayerViewModel
    @ObservedObject var albunsViewModel: AlbunsViewModel
    @ObservedObject var musicsViewModel: MusicsViewModel
    @ObservedObject var libraryViewModel: LibraryViewModel
    @State private var searchTerm = ""

    private var displayedAlbums: [Album] {
        guard !searchTerm.isEmpty else { return albunsViewModel.albuns }
        return albunsViewModel.albuns.filter { album in
            album.album.localizedCaseInsensitiveContains(searchTerm) ||
                album.artist.localizedCaseInsensitiveContains(searchTerm) ||
                album.musics.contains { $0.musicTitle.localizedCaseInsensitiveContains(searchTerm) }
        }
    }

    private var availableAlbumLetters: [String] {
        var letters: [String] = []
        for album in displayedAlbums {
            guard let firstCharacter = album.album.first else { continue }
            let letter = String(firstCharacter).uppercased()
            if letters.last != letter { letters.append(letter) }
        }
        return letters
    }

    private func selectAlbum(_ album: Album) {
        albunsViewModel.idAlbumSelected = album.id
        albunsViewModel.albumSelected = album
        albunsViewModel.filePathCover = album.musics.first?.filePath ?? ""
    }

    private func navigateAlbum(by offset: Int) {
        guard let currentIndex = displayedAlbums.firstIndex(where: { $0.id == albunsViewModel.albumSelected.id }) else { return }
        let nextIndex = currentIndex + offset
        guard displayedAlbums.indices.contains(nextIndex) else { return }
        selectAlbum(displayedAlbums[nextIndex])
    }

    var body: some View {
        VStack {
            Image(nsImage: Id3TagUtils.getImageCover(path: albunsViewModel.filePathCover) ?? NSImage())
                .resizable()
                .frame(width: 250, height: 250, alignment: .bottom)
                .scaledToFit()
                .aspectRatio(contentMode: .fit)
                .border(.black)
                .padding()
            
            Text(verbatim: albunsViewModel.albumSelected.album)
                .font(.title)
            Text(verbatim: albunsViewModel.albumSelected.artist)
                .font(.title3)
            Text(verbatim: String(albunsViewModel.albumSelected.year))
                .font(.caption2)
            Text(verbatim: albunsViewModel.albumSelected.genre)
                .font(.caption2)
            HStack {
                Button(String(), systemImage: "backward", action: {
                    navigateAlbum(by: -1)
                })
                .keyboardShortcut(.leftArrow, modifiers: [])
                .help("Álbum anterior (←)")
                .font(.system(size: 30))
                .frame(width: 300, height: 50, alignment: .center)
                
                Button(String(), systemImage: "forward", action: {
                    navigateAlbum(by: 1)
                })
                .keyboardShortcut(.rightArrow, modifiers: [])
                .help("Próximo álbum (→)")
                .font(.system(size: 30))
                .frame(width: 300, height: 50, alignment: .center)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(availableAlbumLetters, id: \.self) { letter in
                        Button(letter, action: {
                            guard let album = displayedAlbums.first(where: {
                                String($0.album.first ?? Character(" ")).uppercased() == letter
                            }) else { return }
                            selectAlbum(album)
                        })
                        .help("Ir para álbuns iniciados com \(letter)")
                    }
                }
            }
            .padding(.horizontal)
            Table(albunsViewModel.albumSelected.musics, selection: $albunsViewModel.idMusicSelected) {
                TableColumn(LocalizedStringKey("text_favorite")) { music in
                    Button {
                        albunsViewModel.toggleFavorite(music: music)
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
                    let album = albunsViewModel.albumSelected
                    Button(String(), systemImage: "play.fill") {
                        musicPlayerViewModel.startPlayback(music: music.asMusic(album: album),
                                                           queue: album.musics.map { $0.asMusic(album: album) },
                                                           origin: .albuns)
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
                TableColumn(LocalizedStringKey("text_lyric")) { music in
                    if music.hasLyric {
                        Image(systemName: "music.note.tv")
                    }
                }
                .width(50)
                TableColumn(LocalizedStringKey("text_last_update")) { music in
                    Text(music.lastUpdate.formatted(date: .numeric, time: .shortened))
                }
                TableColumn(LocalizedStringKey("text_last_execution")) { music in
                    // LastExecution is stored as -1 when the music was never played
                    if music.lastExecution.timeIntervalSince1970 >= 0 {
                        Text(music.lastExecution.formatted(date: .numeric, time: .shortened))
                    }
                }
                TableColumn(LocalizedStringKey("text_count_execution")) { music in
                    Text("\(music.countExecution)")
                }
                .alignment(.trailing)
            }
            .padding()
            .onTapGesture(count: 2) {
                let album = albunsViewModel.albumSelected
                guard let selected = album.musics.first(where: { $0.id == albunsViewModel.idMusicSelected }) else { return }
                musicPlayerViewModel.startPlayback(music: selected.asMusic(album: album),
                                                   queue: album.musics.map { $0.asMusic(album: album) },
                                                   origin: .albuns)
            }
            .onChange(of: albunsViewModel.idMusicSelected) { oldSelected, newSelected in
                albunsViewModel.setIdSelection(selection: (newSelected ?? UUID()))
                let album = albunsViewModel.albumSelected
                if let selected = album.musics.first(where: { $0.id == newSelected }) {
                    musicPlayerViewModel.setPendingSelection(music: selected.asMusic(album: album),
                                                             queue: album.musics.map { $0.asMusic(album: album) },
                                                             origin: .albuns)
                }
            }
        }
        .padding()
        .toolbar {
            ToolbarItem(placement: .navigation) {
                MusicPlayerView(musicsPlayerViewModel: musicPlayerViewModel, selection: $albunsViewModel.idMusicSelected)
            }
            ToolbarItem(placement: .primaryAction) {
                PlaylistToolbarActions(musicsViewModel: musicsViewModel,
                                       libraryViewModel: libraryViewModel)
            }
        }
        .searchable(text: $searchTerm)
        .onChange(of: searchTerm) { _, _ in
            guard !displayedAlbums.contains(where: { $0.id == albunsViewModel.albumSelected.id }),
                  let firstAlbum = displayedAlbums.first else { return }
            selectAlbum(firstAlbum)
        }
        .onAppear {
            if musicPlayerViewModel.originCurrentMusic == .albuns,
               let activeID = musicPlayerViewModel.currentMusic?.idServer,
               let album = albunsViewModel.albuns.first(where: { $0.musics.contains(where: { $0.idServer == activeID }) }),
               let active = album.musics.first(where: { $0.idServer == activeID }) {
                selectAlbum(album)
                albunsViewModel.idMusicSelected = active.id
            } else if musicPlayerViewModel.currentMusic == nil {
                let album = albunsViewModel.albumSelected
                if let candidate = album.musics.first(where: { $0.id == albunsViewModel.idMusicSelected }) ?? album.musics.first {
                    musicPlayerViewModel.setPendingSelection(music: candidate.asMusic(album: album),
                                                             queue: album.musics.map { $0.asMusic(album: album) },
                                                             origin: .albuns)
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("playerActiveTrackChanged"))) { notification in
            guard notification.userInfo?["origin"] as? MusicContentViewType == .albuns,
                  let idServer = notification.userInfo?["idServer"] as? Int,
                  let album = albunsViewModel.albuns.first(where: { $0.musics.contains(where: { $0.idServer == idServer }) }),
                  let active = album.musics.first(where: { $0.idServer == idServer }) else { return }
            selectAlbum(album)
            albunsViewModel.idMusicSelected = active.id
        }
    }
}

private extension AlbumMusic {
    func asMusic(album: Album) -> Music {
        Music(id: id,
              seq: seq,
              idServer: idServer,
              artist: album.artist,
              album: album.album,
              year: album.year,
              track: track,
              musicTitle: musicTitle,
              genre: album.genre,
              duration: duration,
              filePath: filePath,
              hasLyric: hasLyric,
              isFavorite: isFavorite,
              lastUpdate: lastUpdate,
              lastExecution: lastExecution,
              countExecution: countExecution)
    }
}

#Preview {
    let musicPlayerViewModel = MusicPlayerViewModel()
    AlbunsView(musicPlayerViewModel: musicPlayerViewModel,
               albunsViewModel: AlbunsViewModel(musicPlayerViewModel: musicPlayerViewModel),
               musicsViewModel: MusicsViewModel(musicPlayerViewModel: musicPlayerViewModel),
               libraryViewModel: LibraryViewModel())
}
