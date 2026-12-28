//
//  MusicPlayerView.swift
//  NinoMusicServer
//
//  Created by Luiz Guilherme Machado on 05/09/25.
//

import SwiftUI
import UniformTypeIdentifiers
import AppKit

struct MusicPlayerView: View {
    @ObservedObject var musicsPlayerViewModel: MusicPlayerViewModel
    @Binding var selection: UUID?
    
    @State private var isMovingSlider = false
    @State var dragGestureValue: DragGesture.Value?
    @State private var showingLyrics = false
    @State private var showingVisualizer = false
    @State private var showingShaderImporter = false
    @State private var selectedShaderCode = Self.audioVisualizerShader
    @State private var shaderFileName = "Circuit Tunnel (padrão)"
    @State private var shaderImportError: String?
    @StateObject private var visualizerWindowController = FullscreenAudioVisualizerWindowController()
    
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

            Button(String(), systemImage: "waveform") {
                showingVisualizer.toggle()
            }
            .font(.system(size: 22))
            .buttonStyle(.borderless)
            .help(showingVisualizer ? "Ocultar animação do áudio" : "Mostrar animação do áudio")
            .accessibilityLabel(showingVisualizer ? "Ocultar animação do áudio" : "Mostrar animação do áudio")
            .popover(isPresented: $showingVisualizer, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Animação do áudio")
                        .font(.headline)
                    HStack {
                        Button("Tela cheia", systemImage: "arrow.up.left.and.arrow.down.right") {
                            visualizerWindowController.present(player: musicsPlayerViewModel,
                                                               shaderCode: selectedShaderCode,
                                                               shaderName: shaderFileName)
                        }
                        Menu {
                            Button("Circuit Tunnel (padrão)") {
                                selectedShaderCode = Self.audioVisualizerShader
                                shaderFileName = "Circuit Tunnel (padrão)"
                                visualizerWindowController.updateShader(code: selectedShaderCode, name: shaderFileName)
                            }
                            ForEach(1...10, id: \.self) { index in
                                Button(String(format: "ShaderToy %02d", index)) {
                                    loadBundledShader(named: String(format: "ShaderToy%02d", index))
                                }
                            }
                        } label: {
                            Label(shaderFileName, systemImage: "sparkles")
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer()
                        Button("Abrir…", systemImage: "folder") {
                            showingShaderImporter = true
                        }
                    }
                    ShaderVisualizerView(shaderCode: selectedShaderCode,
                                         audioData: musicsPlayerViewModel.visualizerSamples)
                        .frame(width: 460, height: 190)
                        .background(Color.black)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
                .padding(16)
                .frame(width: 492)
            }
            .offset(y: 5)

            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: musicsPlayerViewModel.currentMusic?.musicTitle ?? "")
                    .font(.title3)
                    .lineLimit(1)
                    .shadow(color: .black.opacity(0.45), radius: 2)
                Text(verbatim: musicsPlayerViewModel.currentMusic?.artist ?? "")
                    .font(.caption2)
                    .lineLimit(1)
                    .shadow(color: .black.opacity(0.45), radius: 2)
            }
            .frame(width: 500, height: 49, alignment: .leading)
        }
        .sheet(isPresented: $showingLyrics) {
            LyricView(lyricText: musicsPlayerViewModel.getLyrics() ?? "Falha ao obter letra da música \"\(musicsPlayerViewModel.currentMusic?.musicTitle ?? "Desconhecida")\".")
        }
        .fileImporter(isPresented: $showingShaderImporter,
                      allowedContentTypes: Self.shaderFileTypes,
                      allowsMultipleSelection: false) { result in
            loadShaderFile(from: result)
        }
        .alert("Não foi possível abrir o shader", isPresented: Binding(
            get: { shaderImportError != nil },
            set: { if !$0 { shaderImportError = nil } }
        )) {
            Button("OK") { shaderImportError = nil }
        } message: {
            Text(shaderImportError ?? "")
        }
    }


    private static let shaderFileTypes: [UTType] = [
        .plainText,
        .sourceCode,
        UTType(filenameExtension: "glsl") ?? .plainText,
        UTType(filenameExtension: "frag") ?? .plainText,
        .json
    ]

    private func loadBundledShader(named name: String) {
        let url = Bundle.main.url(forResource: name, withExtension: "glsl", subdirectory: "Resources/Shaders")
            ?? Bundle.main.url(forResource: name, withExtension: "glsl", subdirectory: "Shaders")
            ?? Bundle.main.url(forResource: name, withExtension: "glsl")
        guard let url,
              let contents = try? String(contentsOf: url, encoding: .utf8),
              let code = Self.extractShaderCode(from: contents) else {
            shaderImportError = "Não foi possível carregar o shader \(name)."
            return
        }
        selectedShaderCode = code
        shaderFileName = name
        visualizerWindowController.updateShader(code: code, name: name)
    }

    private func loadShaderFile(from result: Result<[URL], Error>) {
        guard case .success(let urls) = result, let url = urls.first else {
            if case .failure(let error) = result, (error as? CocoaError)?.code != .userCancelled {
                shaderImportError = error.localizedDescription
            }
            return
        }

        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }

        do {
            let contents = try String(contentsOf: url, encoding: .utf8)
            guard let code = Self.extractShaderCode(from: contents) else {
                shaderImportError = "O arquivo deve conter código Shadertoy com a função mainImage."
                return
            }
            selectedShaderCode = code
            shaderFileName = url.lastPathComponent
            visualizerWindowController.updateShader(code: code, name: shaderFileName)
        } catch {
            shaderImportError = error.localizedDescription
        }
    }

    private static func extractShaderCode(from contents: String) -> String? {
        if let data = contents.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            let shader = object["Shader"] as? [String: Any] ?? object
            if let passes = shader["renderpass"] as? [[String: Any]] {
                let imagePass = passes.first(where: { ($0["type"] as? String)?.lowercased() == "image" }) ?? passes.first
                if let code = imagePass?["code"] as? String, code.contains("mainImage") {
                    return code
                }
            }
        }
        return contents.contains("mainImage") ? contents : nil
    }

    private static let audioVisualizerShader = """
            /*
                I wanna start making a tunnel with a grid of boxes or vexels well see.
                I got inspired by the awakening of ultron, the scene was like a server
                with cubes circuit style. But today I just saw some christmas gifts.

                I usually spend a lot of time in the shapes, maybe this time I should
                spend more time in matrerials and light and see how that goes.

                The last shader looked like xmas gifts for me, to my wife it looked like
                morgue, my ideal inspiration was more circuit, inside a computer kind of
                thing so I think I should go with a transparent material, I've used an
                interesting formula from Shane so maybe I'll use that one.

                Okay this is looking good. I have 20fps extras to try to add more things.
            */

            #define R iResolution.xy

            // vec3 to float.
            float hash31(vec3 p){
                return fract(sin(dot(p, vec3(12.989, 78.233, 57.263)))*43758.5453);
            }

            // iq
            float sdBox( vec3 p, vec3 b )
            {
              vec3 q = abs(p) - b;
              return length(max(q,0.0)) + min(max(q.x,max(q.y,q.z)),0.0);
            }

            // @Shane
            // Speaking of lazy, here's some global glow variables. :D
            // Glow: XYZ is for color (unused), and W is for individual
            // blocks.
            vec3 gID;
            float gCore;

            float gCoreD;
            vec3 gCoreID;
            float gAudioLevel;

            vec4 gGlow = vec4(0);


            // Create the wall of boxes, I should use some mirrors, the wall seems kind of
            // empty so maybe I'll try something else.
            float map(vec3 p)
            {
                vec3 p1 = p, p2 = p;

                vec2 a = abs(p1.xy);

                // put the nearer wall on y, so every wall becomes the same wall
                //if (a.x > a.y) a = a.yx;
                p1.xy = a;
                p1.y -= 8.;

                p1.y = abs(p1.y) - 4.;

                // cells
                float celx = 2., celz = 2.;

                vec2 id1 = floor(p1.xz/celx) + .5;

                // repetition
                p1 = vec3(
                        mod(p1.x, celx) - .5*celx,
                        p1.y,
                        mod(p1.z, celx) - .5*celx
                        );


                // another way to have more boxes in the background might use it later
                p2.x = abs(p2.x) - 5.;

                // side boxes repeat in y z,
                vec2 id2 = floor(vec2((p2.y + 4.)/celz, p2.z/celx)) + .5;

                // repetition
                p2 = vec3(
                        p2.x + 0.,
                        mod(p2.y, celz) - .5*celz,
                        mod(p2.z, celx) - .5*celx
                        );

                // height
                float h1 = hash31(vec3(id1, 1.)) * 0.5 + 0.6,
                      h2 = hash31(vec3(id2, 2.)) * 0.5 + 0.4;


                // lights animation.
                gGlow.w = smoothstep(.992, .997, sin(h1*6.2831 + iTime/4. + gAudioLevel*.25)*.5 + .5);

                //gGlow.w = rnd>.05? 0. : 1.; // Static version.

                // boxes
                float d1 = abs(sdBox(p1,vec3(h2,h1,0.5))) - 0.01;
                float d4 = abs(sdBox(p1,vec3(0.7/4.,h1/4.,0.5/4.))) - 0.0;

                // remove the boxes overlapping
                if (id1.x < 3. && id1.x > 2.){ d1 = 1e5; d4 = 1e5;}

                // left right
                float d2 = abs(sdBox(p2,vec3(h2, h1,0.5))) -0.01;
                float d3 = abs(sdBox(p2,vec3(h2/3., 0.2,0.15))) -0.0;

                // the core counts for its own cell too
                gID = min(d1,d4) < min(d2,d3) ? vec3(id1, 1.) : vec3(id2, 2.);

                // is the core closer than the glass?
                gCore = min(d3,d4) < min(d1,d2) ? 1. : 0.;

                // nearest core and its cell, for its light
                gCoreD = min(d3, d4);
                gCoreID = d4 < d3 ? vec3(id1, 1.) : vec3(id2, 2.);

                return min(min(min(d1,d4),d3),d2);
            }

            const vec3  GLOW_COLOR   = vec3(1.00, 0.185, 0.060);
            const float GLOW_STRENGTH= 0.040;
            const float GLOW_FALLOFF = 220.0;

            void mainImage( out vec4 O, in vec2 I )
            {
                // Usa o nível mais recente do áudio enviado pelo player (textura iChannel0).
                gAudioLevel = texture(iChannel0, vec2(0.99, 0.5)).r;
                vec2 uv = (2. * I - R.xy) / R.y;

                // A câmera acelera e oscila suavemente conforme a intensidade da música.
                vec3 ro = vec3(gAudioLevel*0.18*sin(iTime*2.0),
                               gAudioLevel*0.18*cos(iTime*1.7),
                               -iTime*3.0 + 0.45*sin(iTime*3.0)*gAudioLevel),
                     rd = normalize(vec3(uv, -1)), p, col=vec3(0,0,0.1);

                float dt = 0.;

                // Zero out the glow.
                vec3 glow = vec3(0);


                // @Shane transparency
                // Ray distance, bail out layer number, surface distance and normalized accumulated distance.
                float t=0., layers=0., d, aD, sOne, sTwo;

                // Unit ray jitter is another way to hide artifacts. It can also trick the viewer into believing
                // something hard core, like global illumination, is happening. :)
                rd *= 0.985 + hash31(rd)*.05;

                // Surface distance threshold. Smaller numbers give a sharper object. I deliberately
                // wanted some blur, so bumped it up slightly.
                float thD = .015 + gAudioLevel*.018; // + smoothstep(-0.2, 0.2, sin(iTime*1.75 - 3.14159*0.4))*0.025;

                // add a refraction ray direction
                vec3 refRd = vec3(0);

                // save the glow now, before calcNormal calls map again
                //vec3 svGlow = gGlow.xyz;

                for(int i = 0; i<70; i++)
                {
                    // Break conditions. Anything that can help you bail early usually increases frame rate.
                    if(layers>20. || col.x<0.0 || dt>20.) break;

                    p = ro + rd*dt;

                    float h = map(p);

                    // nearest core's color: same +70. seed as the cores
                    vec3 coreCol = hash31(gCoreID + vec3(0, 0, 70.)) > .5
                                 ? vec3(1., .12, .04) : vec3(.1, .45, 1.);

                    // If we get within a certain distance of the surface, accumulate some surface values.
                    // Values further away have less influence on the total.
                    //
                    // aD - Accumulated distance. I interpolated aD on a whim (see below), because it seemed
                    // to look nicer.
                    //
                    // 1/.(1. + t*t*.25) - Basic distance attenuation. Feel free to substitute your own.
                    // Normalized distance from the surface threshold value to our current isosurface value.
                    // this is an abs value function going down from 1 on the y ^ axis at 0 on the x
                    // axis between .02
                    aD = (thD-abs(h)*5./15.)/thD;

                    if(aD>0.) {
                        // one random number per box picks the glass color
                        float m = hash31(gID);
                        // dim glass, lit by its core, fading with distance

                        vec3 albedo = vec3(1);//vec3(0.9,0,.2);
                        //if (m > .5)  albedo = vec3(.1, .8, .9);
                        //if (m > .7) albedo = vec3(.4, .15, .9);

                        // two more random numbers per box; new seeds so glow doesn't follow color
                        float s = hash31(gID + vec3(0, 0, 50.)),
                              r = hash31(gID + vec3(0, 0, 20.));

                        // some boxes will glow now
                        float w = .1 + (.3 + gAudioLevel*.7)*sin(iTime*6. + r*6.2831),
                              g = step(.5, s)*smoothstep(.1, .5, w);

                        // cores glow red or blue; own seed per box
                        if (gCore > .5) {
                            float c = hash31(gID + vec3(0, 0, 70.));
                            albedo = c > .5 ? vec3(1., .12, .04)*2.5 * (.5 + 5.*g)
                                            : vec3(.1, .45, 1.)*2.5 *(.5 + 5.*g);
                        }
                        // Smoothly interpolate the accumulated surface distance value, then apply some
                        // basic falloff (fog, if you prefer) using the camera to surface distance, "t."
                        // glow only brightens this layer, so add it and never multiply col
                        col += albedo*aD*aD*(5. - 2.*aD) / (1. + dt*dt*.2)*.31 *(.2 + 1.*g);

                        layers++;
                    }
                    // one step size, used by the glow and the march
                    float stp = max(abs(h)*.5, thD*1.2),

                    // glowing parameters
                          dFrame = gCoreD,
                          fall    = 2.0 / (1.0 + dFrame*dFrame*GLOW_FALLOFF),
                          mask    = smoothstep(2., 0.0, abs(dFrame));

                    col += coreCol*40.*(1.0 + gAudioLevel*3.0)*stp*fall*mask / (1. + dt*dt*.2);

                    dt += stp;

                }


                // fog
                //col = mix(col, vec3(0,0,0.1), 1.0 - exp(-0.0001 * dt * dt * dt));
                col = 1. - exp( -col );

                O = vec4(col,1);
            }
    """
}

@MainActor
private final class FullscreenAudioVisualizerWindowController: ObservableObject {
    @Published private(set) var shaderCode = ""
    @Published private(set) var shaderName = ""

    private var window: NSWindow?

    func present(player: MusicPlayerViewModel, shaderCode: String, shaderName: String) {
        self.shaderCode = shaderCode
        self.shaderName = shaderName

        if let window, window.isVisible {
            window.makeKeyAndOrderFront(nil)
            if !window.styleMask.contains(.fullScreen) {
                window.toggleFullScreen(nil)
            }
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1100, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Nino Music — Animação"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.fullScreenPrimary]
        window.contentView = NSHostingView(rootView: FullscreenAudioVisualizerView(
            player: player,
            controller: self
        ))
        window.center()
        self.window = window
        window.makeKeyAndOrderFront(nil)
        DispatchQueue.main.async { [weak window] in
            window?.toggleFullScreen(nil)
        }
    }

    func updateShader(code: String, name: String) {
        shaderCode = code
        shaderName = name
    }

    func close() {
        let currentWindow = window
        window = nil
        currentWindow?.close()
    }
}

@MainActor
private struct FullscreenAudioVisualizerView: View {
    @ObservedObject var player: MusicPlayerViewModel
    @ObservedObject var controller: FullscreenAudioVisualizerWindowController

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ShaderVisualizerView(shaderCode: controller.shaderCode,
                                 audioData: player.visualizerSamples)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black)

            Button(action: controller.close) {
                Label("Sair da tela cheia", systemImage: "xmark")
                    .labelStyle(.iconOnly)
                    .font(.title2.weight(.semibold))
                    .padding(12)
                    .background(.black.opacity(0.55), in: Circle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white)
            .padding(28)
            .help("Sair da tela cheia (Esc)")

            VStack(alignment: .leading, spacing: 4) {
                if let music = player.currentMusic {
                    Text(music.musicTitle)
                        .font(.title2.weight(.semibold))
                        .lineLimit(1)
                    Text(music.artist)
                        .font(.headline)
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1)
                } else {
                    Text(controller.shaderName)
                        .font(.headline)
                }
            }
            .foregroundStyle(.white)
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .allowsHitTesting(false)
        }
        .ignoresSafeArea()
        .onExitCommand(perform: controller.close)
    }
}
