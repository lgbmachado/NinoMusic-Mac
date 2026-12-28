//
//  ShaderVisualizerView.swift
//  AudioAnimation
//
//  Created by Luiz Guilherme Baptista Machado on 16/12/26.
//

import SwiftUI
import WebKit

struct ShaderVisualizerView: NSViewRepresentable {
    let shaderCode: String
    var audioData: [Float] // Array normalizado (0.0 a 1.0) com as frequências (ex: 64 bandas)

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        let webView = WKWebView(frame: .zero, configuration: config)
        
        // Torna o fundo transparente caso queira sobrepor à interface do player
        webView.setValue(false, forKey: "drawsBackground")
        webView.navigationDelegate = context.coordinator
        
        // Carrega o motor WebGL embutido
        webView.loadHTMLString(Self.htmlTemplate, baseURL: nil)
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        // Se o usuário trocou o arquivo de preset, recompila o shader
        if context.coordinator.currentShader != shaderCode {
            context.coordinator.currentShader = shaderCode
            if context.coordinator.isLoaded {
                injectShader(shaderCode, into: webView)
            }
        }

        // Envia o array de áudio para a GPU via JS
        if context.coordinator.isLoaded && !audioData.isEmpty {
            let jsArray = "[" + audioData.map { String(format: "%.3f", $0) }.joined(separator: ",") + "]"
            webView.evaluateJavaScript("window.updateAudio(\(jsArray));", completionHandler: nil)
        }
    }

    private func injectShader(_ code: String, into webView: WKWebView) {
        // Codifica em Base64 para evitar problemas com quebras de linha e aspas no JS
        if let base64 = code.data(using: .utf8)?.base64EncodedString() {
            webView.evaluateJavaScript("window.loadShader(atob('\(base64)'));", completionHandler: nil)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    class Coordinator: NSObject, WKNavigationDelegate {
        var parent: ShaderVisualizerView
        var currentShader: String = ""
        var isLoaded = false

        init(parent: ShaderVisualizerView) { self.parent = parent }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            isLoaded = true
            parent.injectShader(parent.shaderCode, into: webView)
        }
    }

    // Motor WebGL 2 compatível com a sintaxe padrão do Shadertoy
    static let htmlTemplate = """
    <!DOCTYPE html>
    <html>
    <head>
    <style>
      body, html { margin: 0; padding: 0; overflow: hidden; background: #000; width: 100%; height: 100%; }
      canvas { width: 100%; height: 100%; display: block; }
      #error { position: absolute; top: 10px; left: 10px; color: #ff5555; font-family: monospace; white-space: pre-wrap; z-index: 10; }
    </style>
    </head>
    <body>
    <div id="error"></div>
    <canvas id="glcanvas"></canvas>
    <script>
      const canvas = document.getElementById('glcanvas');
      const errDiv = document.getElementById('error');
      const gl = canvas.getContext('webgl2');

      if (!gl) {
        errDiv.textContent = "WebGL 2 não suportado nesta WKWebView.";
      }

      let program = null;
      let startTime = performance.now();
      let frameNumber = 0;

      // CORREÇÃO 1: Alinhamento de 1 byte para texturas de qualquer tamanho (ex: 64 bytes)
      gl.pixelStorei(gl.UNPACK_ALIGNMENT, 1);

      const audioTex = gl.createTexture();
      gl.bindTexture(gl.TEXTURE_2D, audioTex);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
      gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
      // Inicializa com 1 pixel preto para evitar textura incompleta no primeiro frame
      gl.texImage2D(gl.TEXTURE_2D, 0, gl.R8, 1, 1, 0, gl.RED, gl.UNSIGNED_BYTE, new Uint8Array([0]));

      window.updateAudio = function(fftArray) {
        if (!gl || !fftArray || fftArray.length === 0) return;
        const data = new Uint8Array(fftArray.map(v => Math.min(255, Math.max(0, Math.floor(v * 255)))));
        gl.bindTexture(gl.TEXTURE_2D, audioTex);
        gl.texImage2D(gl.TEXTURE_2D, 0, gl.R8, data.length, 1, 0, gl.RED, gl.UNSIGNED_BYTE, data);
      };

      // CORREÇÃO 2: Quebra de linha obrigatória após #version 300 es
      const vsSource = `#version 300 es
    in vec4 aPosition;
    void main() {
    gl_Position = aPosition;
    }
    `;

      window.loadShader = function(userCode) {
        errDiv.textContent = "";
        const fsSource = `#version 300 es
    precision highp float;
    uniform vec3 iResolution;
    uniform float iTime;
    uniform sampler2D iChannel0;
    uniform int iFrame;
    uniform vec4 iMouse;
    out vec4 fragColor;
    
    ${userCode}
    
    void main() {
    mainImage(fragColor, gl_FragCoord.xy);
    }
    `;

        const vs = compile(gl.VERTEX_SHADER, vsSource);
        const fs = compile(gl.FRAGMENT_SHADER, fsSource);
        if (!vs || !fs) return;

        const newProgram = gl.createProgram();
        gl.attachShader(newProgram, vs);
        gl.attachShader(newProgram, fs);
        gl.linkProgram(newProgram);

        if (!gl.getProgramParameter(newProgram, gl.LINK_STATUS)) {
          errDiv.textContent = "Link Error: " + gl.getProgramInfoLog(newProgram);
          return;
        }

        program = newProgram;
        const buf = gl.createBuffer();
        gl.bindBuffer(gl.ARRAY_BUFFER, buf);
        gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1,-1, 1,-1, -1,1, 1,1]), gl.STATIC_DRAW);
        const loc = gl.getAttribLocation(program, 'aPosition');
        gl.enableVertexAttribArray(loc);
        gl.vertexAttribPointer(loc, 2, gl.FLOAT, false, 0, 0);
      };

      function compile(type, src) {
        const s = gl.createShader(type);
        gl.shaderSource(s, src);
        gl.compileShader(s);
        if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) {
          errDiv.textContent = "Shader Error:\\n" + gl.getShaderInfoLog(s);
          return null;
        }
        return s;
      }

      function render() {
        const dpr = window.devicePixelRatio || 1;
        const width = Math.floor(canvas.clientWidth * dpr);
        const height = Math.floor(canvas.clientHeight * dpr);

        if (canvas.width !== width || canvas.height !== height) {
          canvas.width = width;
          canvas.height = height;
          gl.viewport(0, 0, width, height);
        }

        if (program && width > 0 && height > 0) {
          gl.useProgram(program);
          gl.uniform3f(gl.getUniformLocation(program, 'iResolution'), width, height, 1.0);
          gl.uniform1f(gl.getUniformLocation(program, 'iTime'), (performance.now() - startTime) / 1000.0);
          gl.uniform1i(gl.getUniformLocation(program, 'iFrame'), frameNumber++);
          gl.uniform4f(gl.getUniformLocation(program, 'iMouse'), 0, 0, 0, 0);
          gl.activeTexture(gl.TEXTURE0);
          gl.bindTexture(gl.TEXTURE_2D, audioTex);
          gl.uniform1i(gl.getUniformLocation(program, 'iChannel0'), 0);
          gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
        }
        requestAnimationFrame(render);
      }
      requestAnimationFrame(render);
    </script>
    </body>
    </html>
    """

}
