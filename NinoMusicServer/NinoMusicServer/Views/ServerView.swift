//
//  ServerView.swift
//  NinoMusicServer
//
//  Created by Luiz Guilherme Machado on 05/08/24.
//

import SwiftUI
import CoreImage.CIFilterBuiltins

struct ServerView: View {
    @ObservedObject var serverViewModel: ServerViewModel
    
    var tableData: [ServerLog] {
        return serverViewModel.logs
    }
    
    @State private var showAlert = false
    private let qrContext = CIContext()
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Protocolo", selection: $serverViewModel.sharingProtocol) {
                ForEach(MusicSharingProtocol.allCases) { sharingProtocol in
                    Text(sharingProtocol.rawValue).tag(sharingProtocol)
                }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 280)
            .disabled(serverViewModel.isRunning)

            if let webAppURL = serverViewModel.webAppURL,
               let qrImage = makeQRCode(for: webAppURL) {
                HStack(spacing: 16) {
                    Image(nsImage: qrImage)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: 144, height: 144)
                        .accessibilityLabel("QR code para acessar o app Web")

                    VStack(alignment: .leading, spacing: 6) {
                        Text("App Web disponível")
                            .font(.headline)
                        Text(webAppURL.absoluteString)
                            .font(.system(.body, design: .monospaced))
                            .textSelection(.enabled)
                        Text("Escaneie o QR code para abrir no navegador.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(12)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
            }

            Table(tableData) {
                TableColumn(LocalizedStringKey("text_date_time")) {serverLog in
                    Text(DateString(serverLog.dateTime))
                }
                .width(140)
                TableColumn(LocalizedStringKey("text_type")) { serverLog in
                    switch serverLog.type {
                    case .info:
                        Image(systemName: ServerLogType.info.iconName)
                    case .warning:
                        Image(systemName: ServerLogType.warning.iconName)
                    case .error:
                        Image(systemName: ServerLogType.error.iconName)
                    }
                }
                .width(40)
                .alignment(.center)
                TableColumn(LocalizedStringKey("text_description"), value: \.descr)
            }
        }
        .padding()
        .confirmationDialog(LocalizedStringKey("text_confirm_start_server"), isPresented: $showAlert) {
            Button(LocalizedStringKey("text_yes")) {
                serverViewModel.startMusicServer()
            }
            Button(LocalizedStringKey("text_no"), role: .cancel) {
            }
        }
        .dialogIcon(Image(systemName: "server.rack"))
        .toolbar {
            ToolbarItem(placement: .navigation) {
                HStack {
                    Button(String(), systemImage: "flag.pattern.checkered.circle", action: {
                        showAlert = true
                    })
                    .font(.system(size: 30))
                    .buttonStyle(.borderless)
                    .disabled(serverViewModel.isRunning)
                    
                    Button(String(), systemImage: "stop.circle", action: {
                        serverViewModel.stopServer()
                    })
                    .font(.system(size: 30))
                    .buttonStyle(.borderless)
                    .disabled(!serverViewModel.isRunning)
                }
            }
        }
    }

    private func makeQRCode(for url: URL) -> NSImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(url.absoluteString.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage,
              let cgImage = qrContext.createCGImage(output, from: output.extent) else {
            return nil
        }
        return NSImage(cgImage: cgImage, size: NSSize(width: 144, height: 144))
    }
    
    func DateString(_ date: Date) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale.current.identifier == "pt_BR" ? Locale(identifier: "pt_BR") : Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = Locale.current.identifier == "pt_BR" ? "dd/MM/yyyy HH:mm:ss" : "MM/dd/yyyy HH:mm:ss"
        return dateFormatter.string(from: date)
    }
}
