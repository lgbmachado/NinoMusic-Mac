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
            .onChange(of: albunsViewModel.idMusicSelected) { oldSelected, newSelected in
                albunsViewModel.setIdSelection(selection: (newSelected ?? UUID()))
                let music = albunsViewModel.musicSelected
                musicPlayerViewModel.setMusicSelected(music: music)
                musicPlayerViewModel.originCurrentMusic = .albuns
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
    }
}

#Preview {
    let musicPlayerViewModel = MusicPlayerViewModel()
    AlbunsView(musicPlayerViewModel: musicPlayerViewModel,
               albunsViewModel: AlbunsViewModel(musicPlayerViewModel: musicPlayerViewModel),
               musicsViewModel: MusicsViewModel(musicPlayerViewModel: musicPlayerViewModel),
               libraryViewModel: LibraryViewModel())
}
