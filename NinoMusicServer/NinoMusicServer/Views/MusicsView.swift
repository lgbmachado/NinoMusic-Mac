//
//  MusicsView.swift
//  NinoMusicServer
//
//  Created by Luiz Guilherme Machado on 05/08/24.
//

import SwiftUI
import UniformTypeIdentifiers

// MARK: MusicsView
struct MusicsView: View {
    @StateObject var musicPlayerViewModel: MusicPlayerViewModel
    @StateObject var musicsViewModel: MusicsViewModel
    @ObservedObject var libraryViewModel: LibraryViewModel
    @State private var sortOrder = [KeyPathComparator(\Music.seq)]
    @State private var searchTerm: String = ""
    @State private var selectionScrollAnchor: UnitPoint = .center
    
    private var displayedMusics: [Music] {
        musicsViewModel.filteredMusics(searchTerm: searchTerm)
    }
    
    @TableColumnBuilder<Music, KeyPathComparator<Music>>
    private var infoColumns: some TableColumnContent<Music, KeyPathComparator<Music>> {
        TableColumn(LocalizedStringKey("text_favorite")) { (music: Music) in
            Button {
                musicsViewModel.toggleFavorite(music: music)
            } label: {
                Image(systemName: music.isFavorite ? "star.fill" : "star")
                    .foregroundStyle(music.isFavorite ? Color.yellow : Color.secondary.opacity(0.3))
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .width(50)
        TableColumn("Reproduzir") { (music: Music) in
            Button(String(), systemImage: "play.fill") {
                musicPlayerViewModel.startPlayback(music: music,
                                                   queue: displayedMusics.sorted(using: sortOrder),
                                                   origin: .musics)
            }
            .buttonStyle(.borderless)
            .help("Reproduzir música")
        }
        .width(50)
        TableColumn(LocalizedStringKey("text_title"), value: \Music.musicTitle) { music in
            Text(verbatim: music.musicTitle)
                .id(music.id)
        }
        TableColumn(LocalizedStringKey("text_artists"), value: \Music.artist)
        TableColumn(LocalizedStringKey("text_album"), value: \Music.album)
        TableColumn(LocalizedStringKey("text_track")) { (music: Music) in
            Text("\(music.track)")
        }
        .width(40)
        .alignment(.trailing)
        TableColumn(LocalizedStringKey("text_year")) { (music: Music) in
            Text("\(music.year)")
        }
        .width(50)
        TableColumn(LocalizedStringKey("text_genre"), value: \Music.genre)
            .width(100)
        TableColumn(LocalizedStringKey("text_lyric")) { (music: Music) in
            if music.hasLyric {
                Image(systemName: "music.note.tv")
            }
        }
        .width(50)
    }
    
    @TableColumnBuilder<Music, KeyPathComparator<Music>>
    private var executionColumns: some TableColumnContent<Music, KeyPathComparator<Music>> {
        TableColumn(LocalizedStringKey("text_last_update")) { (music: Music) in
            Text(music.lastUpdate.formatted(date: .numeric, time: .shortened))
        }
        .width(120)
        TableColumn(LocalizedStringKey("text_last_execution")) { (music: Music) in
            // LastExecution is stored as -1 when the music was never played
            if music.lastExecution.timeIntervalSince1970 >= 0 {
                Text(music.lastExecution.formatted(date: .numeric, time: .shortened))
            }
        }
        .width(120)
        TableColumn(LocalizedStringKey("text_count_execution")) { (music: Music) in
            Text("\(music.countExecution)")
        }
        .width(70)
        .alignment(.trailing)
    }
    
    var body: some View {
        ScrollViewReader { proxy in
            HStack(spacing: 0) {
                Table(displayedMusics, selection: $musicsViewModel.idMusicSelected, sortOrder: $sortOrder) {
                    infoColumns
                    executionColumns
                }
                .onTapGesture(count: 2) {
                    guard let selected = displayedMusics.first(where: { $0.id == musicsViewModel.idMusicSelected }) else { return }
                    musicPlayerViewModel.startPlayback(music: selected,
                                                       queue: displayedMusics.sorted(using: sortOrder),
                                                       origin: .musics)
                }

                AlphabetIndexView(letters: musicsViewModel.availableLetters(in: displayedMusics)) { letter in
                    if let id = musicsViewModel.firstMusicId(forLetter: letter, in: displayedMusics) {
                        if musicsViewModel.idMusicSelected == id {
                            proxy.scrollTo(id, anchor: .top)
                            return
                        }
                        selectionScrollAnchor = .top
                        musicsViewModel.idMusicSelected = id
                    }
                }
            }
            .padding()
            .onChange(of: musicsViewModel.idMusicSelected) { oldSelected, newSelected in
                self.musicsViewModel.setIdSelection(selection: newSelected ?? UUID())
                if let music = displayedMusics.first(where: { $0.id == newSelected }) {
                    musicPlayerViewModel.setPendingSelection(music: music,
                                                             queue: displayedMusics.sorted(using: sortOrder),
                                                             origin: .musics)
                }
                if let newSelected {
                    proxy.scrollTo(newSelected, anchor: selectionScrollAnchor)
                }
                selectionScrollAnchor = .center
            }
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    MusicPlayerView(musicsPlayerViewModel: musicPlayerViewModel,
                                    selection: $musicsViewModel.idMusicSelected)
                }
                ToolbarItem(placement: .primaryAction) {
                    PlaylistToolbarActions(musicsViewModel: musicsViewModel,
                                           libraryViewModel: libraryViewModel)
                }
            }
            .searchable(text: $searchTerm)
            .onAppear {
                if musicPlayerViewModel.originCurrentMusic == .musics,
                   let activeID = musicPlayerViewModel.currentMusic?.idServer,
                   let active = displayedMusics.first(where: { $0.idServer == activeID }) {
                    musicsViewModel.idMusicSelected = active.id
                } else if musicPlayerViewModel.currentMusic == nil,
                          let candidate = displayedMusics.first(where: { $0.id == musicsViewModel.idMusicSelected }) ?? displayedMusics.first {
                    musicPlayerViewModel.setPendingSelection(music: candidate,
                                                             queue: displayedMusics.sorted(using: sortOrder),
                                                             origin: .musics)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: Notification.Name("playerActiveTrackChanged"))) { notification in
                guard notification.userInfo?["origin"] as? MusicContentViewType == .musics,
                      let idServer = notification.userInfo?["idServer"] as? Int,
                      let music = displayedMusics.first(where: { $0.idServer == idServer }) else { return }
                musicsViewModel.idMusicSelected = music.id
            }
        }
    }

}

struct PlaylistToolbarActions: View {
    @ObservedObject var musicsViewModel: MusicsViewModel
    @ObservedObject var libraryViewModel: LibraryViewModel

    @State private var showExportResult = false
    @State private var exportSucceeded = false
    @State private var showImportResult = false
    @State private var importResultMessage = ""

    private var showResultAlert: Binding<Bool> {
        Binding(
            get: { showExportResult || showImportResult },
            set: { isPresented in
                if !isPresented {
                    showExportResult = false
                    showImportResult = false
                }
            }
        )
    }

    private var resultAlertTitle: LocalizedStringKey {
        if showImportResult { return "Importação da playlist" }
        return LocalizedStringKey(exportSucceeded ? "text_export_favorites_success" : "text_export_favorites_error")
    }

    var body: some View {
        HStack {
            Button("Importar playlist M3U", systemImage: "music.note.list") {
                Task { await importFavorites() }
            }
            .help("Importar músicas da playlist como favoritas")

            Button(LocalizedStringKey("text_export_favorites"), systemImage: "star.square.on.square") {
                exportFavorites()
            }
            .help(LocalizedStringKey("text_export_favorites"))
            .disabled(!musicsViewModel.hasFavorites)
        }
        .alert(resultAlertTitle, isPresented: showResultAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            if showImportResult {
                Text(importResultMessage)
            }
        }
    }

    private func exportFavorites() {
        let dialog = NSSavePanel()
        dialog.allowedContentTypes = [.m3uPlaylist]
        dialog.nameFieldStringValue = "Favoritas.m3u"
        if dialog.runModal() == .OK, let url = dialog.url {
            exportSucceeded = musicsViewModel.exportFavoritesToM3U(url: url)
            showExportResult = true
        }
    }

    private func importFavorites() async {
        let dialog = NSOpenPanel()
        dialog.title = "Selecione uma playlist M3U"
        dialog.allowedContentTypes = [.m3uPlaylist]
        dialog.allowsMultipleSelection = false
        dialog.canChooseDirectories = false
        guard dialog.runModal() == .OK, let url = dialog.url else { return }

        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }

        guard let result = await musicsViewModel.importFavoritesFromM3U(url: url, libraryViewModel: libraryViewModel) else {
            importResultMessage = "Não foi possível ler a playlist. Verifique se o arquivo está no formato M3U e tente novamente."
            showImportResult = true
            return
        }

        importResultMessage = "Adicionadas às favoritas: \(result.addedToFavorites). Importadas do disco: \(result.importedFromDisk). Já eram favoritas: \(result.alreadyFavorite). Ignoradas (arquivo ausente ou formato não suportado): \(result.ignoredMissingOrUnsupported)."
        showImportResult = true
    }
}

// MARK: - Alphabet Index View
struct AlphabetIndexView: View {
    let letters: [String]
    let onSelect: (String) -> Void
    
    var body: some View {
        VStack(spacing: 2) {
            ForEach(letters, id: \.self) { letter in
                Button {
                    onSelect(letter)
                } label: {
                    Text(letter)
                        .font(.caption2.bold())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 4)
    }
}


