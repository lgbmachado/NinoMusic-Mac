//
//  ConfigurationsView.swift
//  NinoMusicServer
//
//  Created by Luiz Guilherme Baptista Machado on 27/03/26.
//

import Foundation
import SwiftUI
import ID3TagEditor

struct ConfigurationsView: View {
    @ObservedObject var libraryViewModel: LibraryViewModel
    @ObservedObject var musicsViewModel: MusicsViewModel
    @ObservedObject var tagEditorViewModel: TagEditorViewModel
    @ObservedObject var downloadViewModel: DownloadViewModel
    @ObservedObject var serverViewModel: ServerViewModel

    var body: some View {
        TabView {
            LibraryView(musicsViewModel: musicsViewModel, libraryViewModel: libraryViewModel)
                .tabItem {
                    Label("Biblioteca", systemImage: "folder")
                }
            TagEditorConfig(tagEditorViewModel: tagEditorViewModel)
                .tabItem {
                    Label("Edição de Tags", systemImage: "tag")
                }
            FileNameConfig(tagEditorViewModel: tagEditorViewModel)
                .tabItem {
                    Label("Nome do Arquivo", systemImage: "character.cursor.ibeam")
                }
            DownloadConfig(downloadViewModel: downloadViewModel)
                .tabItem {
                    Label("Download", systemImage: "arrow.down.circle")
                }
            ServerConfig(serverViewModel: serverViewModel)
                .tabItem {
                    Label("Servidor de Música", systemImage: "server.rack")
                }
        }
        .padding(24)
        .frame(minWidth: 680, minHeight: 650)
    }
}

struct TagEditorConfig: View {
    @ObservedObject var tagEditorViewModel: TagEditorViewModel
    
    @State private var inputText: String = ""
    @State private var selectedGenres: [String] = [String]()
    
    var body: some View {
        VStack(alignment: .leading) {
            GroupBox("Capitalização:") {
                VStack(alignment: .leading, spacing: 8) {
                    ComboBox(
                        text: Binding(
                            get: {
                                tagEditorViewModel.selectedCaseTag.description
                            },
                            set: {
                                tagEditorViewModel.selectedCaseTag = CaseKind(rawValue: $0) ?? .uppercase
                            }
                        ),
                        items: CaseKind.allDescriptions,
                        placeholder: "Capitalização:"
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            
            Spacer()
            
            GroupBox("Gêneros:") {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Gêneros selecionados:")
                        .font(.headline)
                    
                    WrapView(items: selectedGenres) { item in
                        HStack(spacing: 6) {
                            Text(item)
                            Button("✕") {
                                selectedGenres.removeAll { $0 == item }
                            }
                            .buttonStyle(.borderless)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.gray.opacity(0.18))
                        .clipShape(Capsule())
                    }
                    
                    Spacer()
                    
                    Text("Adicionar gêneros:")
                        .font(.headline)
                    
                    TextField("Digite um gênero customizado...", text: $inputText)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit {
                            addItem(inputText)
                        }
                    
                    Text("Gêneros prédefinidos:")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    
                    ScrollView {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(Id3TagUtils.genresAvaiables(), id: \.self) { item in
                                Button {
                                    addItem(item)
                                } label: {
                                    HStack(spacing: 8) {
                                        Text("•")
                                        Text(item)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.vertical, 2)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(height: 110)
                    .padding(.vertical, 2)
                    
                    Divider()
                    
                }
            }
        }
        .frame(width: 500, height: 500, alignment: .top)
        .onAppear {
            self.selectedGenres = tagEditorViewModel.genresAvaiables
        }
    }
    
    private func addItem(_ item: String) {
        let trimmed = item.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        guard !selectedGenres.contains(trimmed) else { return }
        
        self.selectedGenres.append(trimmed)
        tagEditorViewModel.genresAvaiables = self.selectedGenres
        inputText = ""
    }
    
}

struct DownloadConfig: View {
    @ObservedObject var downloadViewModel: DownloadViewModel
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Diretório de download:")
                .font(.caption2)
            HStack {
                Text(downloadViewModel.downloadDirectory.path)
                    .font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Button(action: addDiretory) {
                    Image(systemName: "folder.fill")
                        .font(.title2)
                }
                .buttonStyle(.borderless)
            }
            .padding(8)
            .background(Color.gray.opacity(0.12))
            .cornerRadius(8)
            Spacer()
        }
        .frame(width: 500, height: 500, alignment: .top)
    }
    
    func addDiretory() {
        let dialog = NSOpenPanel()
        dialog.title = String(localized: "text_select_dir")
        dialog.showsHiddenFiles = false
        dialog.canChooseFiles = false
        dialog.canChooseDirectories = true
        dialog.allowsMultipleSelection = false
        
        if dialog.runModal() == .OK, let url = dialog.url {
            downloadViewModel.updateDownloadDirectory(url)
        }
    }
}

struct ServerConfig: View {
    @ObservedObject var serverViewModel: ServerViewModel
    
    var body: some View {
        VStack(alignment: .leading) {
            Text("Porta do servidor de músicas:")
                .font(.caption2)
                .padding(.bottom, -7)
            TextField(
                "Porta do servidor",
                text: Binding(
                    get: { String(serverViewModel.serverPort) },
                    set: { serverViewModel.updateServerPort($0) }
                )
            )
            Spacer()
        }
        .frame(width: 500, height: 500, alignment: .top)
    }
}

struct FileNameConfig: View {
    @ObservedObject var tagEditorViewModel: TagEditorViewModel
    
    @State private var inputText: String = ""
    @State private var selectedGenres: [String] = [String]()
    
    var body: some View {
        VStack(alignment: .leading) {
            GroupBox("Capitalização nome do arquivo:") {
                VStack(alignment: .leading, spacing: 8) {
                    ComboBox(
                        text: Binding(
                            get: {
                                tagEditorViewModel.selectedCaseFileName.description
                            },
                            set: {
                                tagEditorViewModel.selectedCaseFileName = CaseKind(rawValue: $0) ?? .uppercase
                            }
                        ),
                        items: CaseKind.allDescriptions,
                        placeholder: "Capitalização:"
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(width: 500, height: 500, alignment: .top)
        .onAppear {
            self.selectedGenres = tagEditorViewModel.genresAvaiables
        }
    }
    
    private func addItem(_ item: String) {
        let trimmed = item.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        guard !selectedGenres.contains(trimmed) else { return }
        
        self.selectedGenres.append(trimmed)
        tagEditorViewModel.genresAvaiables = self.selectedGenres
        inputText = ""
    }
    
}
