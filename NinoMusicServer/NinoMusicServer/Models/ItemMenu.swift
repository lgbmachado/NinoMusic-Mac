//
//  ItemMenu.swift
//  NinoMusicServer
//
//  Created by Luiz Guilherme Machado on 25/02/25.
//

import Foundation

enum ItemMenu: Identifiable, CaseIterable, Hashable {
        
    case home
    case musics
    case artists
    case albuns
    case tags
    case server
    case download
    case configurations
    
    var id: String {
        switch self {
        case .home:
            "home"
        case .musics:
            "musics"
        case .artists:
            "artists"
        case .albuns:
            "albuns"
        case .tags:
            "tags"
        case .server:
            "server"
        case .download:
            "download"
        case .configurations:
            "configurations"
        }
    }
    
    var displayName: String {
        switch self {
        case .home:
            "Início"
        case .musics:
            "Músicas"
        case .artists:
            "Artistas"
        case .albuns:
            "Álbuns"
        case .tags:
            "Editor de Tags"
        case .server:
            "Servidor de Músicas"
        case .download:
            "Download de Músicas"
        case .configurations:
            "Configurações"
        }
    }
    
    var iconName: String {
        switch self {
        case .home:
            "house"
        case .musics:
            "music.note.list"
        case .artists:
            "music.microphone"
        case .albuns:
            "opticaldisc"
        case .tags:
            "tag"
        case .server:
            "server.rack"
        case .download:
            "square.and.arrow.down"
        case .configurations:
            "gearshape"
        }
    }
    
    static var menu: [ItemMenu] {
        [.home, .musics, .artists, .albuns, .tags, .download, .server, .configurations]
    }
}
