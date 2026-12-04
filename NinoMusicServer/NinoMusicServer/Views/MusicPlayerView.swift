//
//  MusicPlayerView.swift
//  NinoMusicServer
//
//  Created by Luiz Guilherme Machado on 05/09/25.
//

import SwiftUI

struct MusicPlayerView: View {
    @ObservedObject var musicsPlayerViewModel: MusicPlayerViewModel
    @Binding var selection: UUID?
    
    @State private var isMovingSlider = false
    @State var dragGestureValue: DragGesture.Value?
    @State private var showingLyrics = false
    
    var body: some View {
        HStack(alignment: .center, spacing: 5) {
            Button(String(), systemImage: "backward.circle", action: {
                musicsPlayerViewModel.playPrevious()
            })
            .font(.system(size: 30))
            .buttonStyle(.borderless)
            .offset(y: 5)
            Button(String(), systemImage: "playpause.circle", action: {
                musicsPlayerViewModel.togglePlayback()
            })
            .font(.system(size: 30))
            .buttonStyle(.borderless)
            .offset(y: 5)
            Button(String(), systemImage: "forward.circle", action: {
                musicsPlayerViewModel.playNext()
            })
            .font(.system(size: 30))
            .buttonStyle(.borderless)
            .offset(y: 5)
            Spacer(minLength: 15)
            Button(String(), systemImage: "music.note.tv", action: {
                if musicsPlayerViewModel.currentMusic?.hasLyric ?? false {
                    showingLyrics.toggle()
                }
            })
            .font(.system(size: 30))
            .buttonStyle(.borderless)
            .offset(y: 5)
            VStack {
                Slider(value: $musicsPlayerViewModel.position, in: 0...max(musicsPlayerViewModel.duration, 1), onEditingChanged: { editing in
                    isMovingSlider = editing
                    if !isMovingSlider {
                        self.musicsPlayerViewModel.setMusicPosition(newPosition: musicsPlayerViewModel.position)
                    }
                })
                .frame(width: 200, height: 20)
                .disabled(musicsPlayerViewModel.currentMusic == nil || musicsPlayerViewModel.duration <= 0)
                Text(verbatim: musicsPlayerViewModel.currentMusic == nil ? "00:00 / 00:00" : "\(musicsPlayerViewModel.timePosition) / \(musicsPlayerViewModel.timeDuration)")
                    .font(.caption2)
            }
            .offset(y: 5)

            Spacer(minLength: 15)
            Image(nsImage: musicsPlayerViewModel.getImageCover() ?? NSImage())
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 37, height: 37, alignment: .center)
                .border(.black)
                .offset(y: 5)

            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: musicsPlayerViewModel.currentMusic?.musicTitle ?? "")
                    .font(.title3)
                    .lineLimit(1)
                Text(verbatim: musicsPlayerViewModel.currentMusic?.artist ?? "")
                    .font(.caption2)
                    .lineLimit(1)
            }
            .frame(width: 500, height: 49, alignment: .leading)
        }
        .sheet(isPresented: $showingLyrics) {
            LyricView(lyricText: musicsPlayerViewModel.getLyrics() ?? "Falha ao obter letra da música \"\(musicsPlayerViewModel.currentMusic?.musicTitle ?? "Desconhecida")\".")
            
        }
    }
}
