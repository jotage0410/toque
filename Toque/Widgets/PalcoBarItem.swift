//
//  PalcoBarItem.swift
//  Toque
//
//  O tema Palco: um nome fixo no canto esquerdo do meio da barra ("title", com "highlight" grifado e "dim" apagado;
//  "toque" sem grifo quando não há título) e o personagem (a tecla do Toque, ou o de palco/character.json) solto no
//  resto. Ele anda, olha em volta, pula, acena e dá pirueta; a cada 6,5 s vira para o nome e grita, e o grito
//  passa pelas letras como uma onda de geleia. Reage aos toques, ao volume, ao mudo e ao brilho do Mac. Tudo em
//  camadas do Core Animation, sem web.
//

import AppKit
import CoreText
import QuartzCore

// MARK: - Cores, fontes e curvas

enum Palco {
    static let mata = NSColor(srgbRed: 12 / 255, green: 43 / 255, blue: 33 / 255, alpha: 1)
    static let papel = NSColor(srgbRed: 246 / 255, green: 248 / 255, blue: 241 / 255, alpha: 1)
    // The theme recolours these (accentColor, stampColor, characterColor): see aplicar(_:).
    static var amarelo = amareloPadrao
    static var manga = mangaPadrao
    static var folha = folhaPadrao
    static let amareloPadrao = NSColor(srgbRed: 1, green: 225 / 255, blue: 74 / 255, alpha: 1)
    static let mangaPadrao = NSColor(srgbRed: 1, green: 122 / 255, blue: 47 / 255, alpha: 1)
    /// The body of the Toque key: the marker yellow.
    static let folhaPadrao = NSColor(srgbRed: 1, green: 225 / 255, blue: 74 / 255, alpha: 1)
    /// The theme's font for titles drawn on the paper (the wordmark, esc, slider numbers) and its weight.
    static var fonte: String?
    static var pesoFonte: CGFloat = 800

    /// Called when a preset loads, before any item is made (reading the controller from an item while it is
    /// still being created crashed the app: recursive dispatch_once).
    static func aplicar(_ theme: Theme) {
        Theme.current = theme
        tinta = theme.textColor ?? mata
        amarelo = theme.accentColor ?? amareloPadrao
        manga = theme.stampColor ?? mangaPadrao
        folha = theme.characterColor ?? folhaPadrao
        PalcoCharacter.reload()
        fonte = theme.font
        pesoFonte = theme.fontWeight ?? 800
    }

    /// A tinta do tema (texto, ícones, réguas, grade): mata no papel, papel na versão Noite. Definida quando o tema
    /// é lido (TouchBarController.loadItemDefinitions): ler o controlador daqui, enquanto ele ainda está sendo criado
    /// e monta a barra, travava o app (dispatch_once recursivo).
    static var tinta: NSColor = mata

    /// Relative luminance (sRGB), 0 black to 1 white.
    static func luminancia(_ cor: NSColor) -> CGFloat {
        guard let c = cor.usingColorSpace(.sRGB) else { return 0.5 }
        func linear(_ v: CGFloat) -> CGFloat { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(c.redComponent) + 0.7152 * linear(c.greenComponent) + 0.0722 * linear(c.blueComponent)
    }

    /// A Bricolage Grotesque da landing, lida de Application Support/Toque/fontes (fonte variável: peso e tamanho
    /// óptico, como o navegador usa). Sem o arquivo, a fonte do sistema no peso mais forte.
    static func bricolage(_ size: CGFloat, peso: CGFloat? = nil) -> NSFont {
        let peso = peso ?? pesoFonte
        if let doTema = ThemeFont.font(fonte, size: size, weight: peso) { return doTema }
        guard let base = bricolageBase else { return NSFont.systemFont(ofSize: size, weight: .heavy) }
        let eixos: [NSNumber: NSNumber] = [
            NSNumber(value: 0x7767_6874): NSNumber(value: Double(peso)), // wght
            NSNumber(value: 0x6F70_737A): NSNumber(value: Double(min(96, max(12, size)))), // opsz
        ]
        let descritor = CTFontDescriptorCreateCopyWithAttributes(base, [kCTFontVariationAttribute as String: eixos] as CFDictionary)
        return CTFontCreateWithFontDescriptor(descritor, size, nil) as NSFont
    }

    private static let bricolageBase: CTFontDescriptor? = {
        let caminho = NSString(string: "~/Library/Application Support/Toque/fontes/bricolage-grotesque.woff2").expandingTildeInPath
        guard FileManager.default.fileExists(atPath: caminho),
              let lista = CTFontManagerCreateFontDescriptorsFromURL(URL(fileURLWithPath: caminho) as CFURL) as? [CTFontDescriptor]
        else { return nil }
        return lista.last
    }()

    // As curvas do ateliê.
    static let ease = CAMediaTimingFunction(controlPoints: 0.25, 0.1, 0.25, 1)
    static let easeOut = CAMediaTimingFunction(controlPoints: 0, 0, 0.58, 1)
    static let suave = CAMediaTimingFunction(controlPoints: 0.22, 1, 0.36, 1)
    static let caindo = CAMediaTimingFunction(controlPoints: 0.55, 0, 1, 0.55)
    static let pousando = CAMediaTimingFunction(controlPoints: 0.2, 0.6, 0.4, 1)
    static let pulo = CAMediaTimingFunction(controlPoints: 0.3, 0.6, 0.4, 1)
    static let andar = CAMediaTimingFunction(controlPoints: 0.45, 0, 0.55, 1)

    /// translate(dx, dy) rotate(graus) scale(sx, sy), na ordem do CSS (a escala primeiro, a translação por último).
    static func tf(_ dx: CGFloat = 0, _ dy: CGFloat = 0, sx: CGFloat = 1, sy: CGFloat = 1, graus: CGFloat = 0) -> CATransform3D {
        var m = CATransform3DMakeScale(sx, sy, 1)
        if graus != 0 { m = CATransform3DConcat(m, CATransform3DMakeRotation(graus * .pi / 180, 0, 0, 1)) }
        return CATransform3DConcat(m, CATransform3DMakeTranslation(dx, dy, 0))
    }

    static func quadros(_ valores: [Any], _ tempos: [Double], dur: Double,
                        curvas: [CAMediaTimingFunction]? = nil, curva: CAMediaTimingFunction = ease,
                        inicio: CFTimeInterval = 0, segurar: Bool = false) -> CAKeyframeAnimation {
        quadros("transform", valores, tempos, dur: dur, curvas: curvas, curva: curva, inicio: inicio, segurar: segurar)
    }

    static func quadros(_ chave: String, _ valores: [Any], _ tempos: [Double], dur: Double,
                        curvas: [CAMediaTimingFunction]? = nil, curva: CAMediaTimingFunction = ease,
                        inicio: CFTimeInterval = 0, segurar: Bool = false) -> CAKeyframeAnimation {
        let a = CAKeyframeAnimation(keyPath: chave)
        a.values = valores.map { ($0 as? CATransform3D).map { NSValue(caTransform3D: $0) } ?? $0 }
        a.keyTimes = tempos.map { NSNumber(value: $0) }
        a.timingFunctions = curvas ?? Array(repeating: curva, count: max(1, valores.count - 1))
        a.duration = dur
        if inicio > 0 { a.beginTime = inicio }
        a.fillMode = segurar ? .both : .backwards
        a.isRemovedOnCompletion = !segurar
        return a
    }

    static func mola(_ chave: String, de: Any?, para: Any, rigidez: CGFloat = 320, amortecimento: CGFloat = 15) -> CASpringAnimation {
        let a = CASpringAnimation(keyPath: chave)
        a.stiffness = rigidez
        a.damping = amortecimento
        a.fromValue = de
        a.toValue = para
        a.duration = a.settlingDuration
        return a
    }

    /// Cair do alto e quicar no chão (f-cai, 0,62 s), para camadas com a âncora no pé.
    static func cair(inicio: CFTimeInterval) -> CAKeyframeAnimation {
        quadros([tf(0, -34), tf(), tf(sx: 1.14, sy: 0.8), tf(0, -4, sx: 0.95, sy: 1.06), tf(sx: 1.03, sy: 0.97), tf()],
                [0, 0.52, 0.62, 0.78, 0.9, 1], dur: 0.62,
                curvas: [caindo, pousando, ease, ease, ease], inicio: inicio)
    }

    static var reduzMovimento: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    /// Pouca Energia: o mascote para de passear e de gritar o nome sozinho; continua reagindo ao toque.
    static var poupar: Bool { ProcessInfo.processInfo.isLowPowerModeEnabled }
}

/// Uma curva cubic-bezier do CSS avaliada à mão, para o que é desenhado quadro a quadro (o grifo dos botões).
struct CurvaBezier {
    let p1x: Double, p1y: Double, p2x: Double, p2y: Double

    func y(_ x: Double) -> Double {
        let x = min(1, max(0, x))
        var t = x
        for _ in 0 ..< 8 {
            let erro = bx(t) - x
            if abs(erro) < 1e-5 { return by(t) }
            let d = dx(t)
            if abs(d) < 1e-6 { break }
            t -= erro / d
        }
        var lo = 0.0, hi = 1.0
        t = x
        while hi - lo > 1e-5 {
            if bx(t) < x { lo = t } else { hi = t }
            t = (lo + hi) / 2
        }
        return by(t)
    }

    private func bx(_ t: Double) -> Double { 3 * (1 - t) * (1 - t) * t * p1x + 3 * (1 - t) * t * t * p2x + t * t * t }
    private func by(_ t: Double) -> Double { 3 * (1 - t) * (1 - t) * t * p1y + 3 * (1 - t) * t * t * p2y + t * t * t }
    private func dx(_ t: Double) -> Double { 3 * (1 - t) * (1 - t) * p1x + 6 * (1 - t) * t * (p2x - p1x) + 3 * t * t * (1 - p2x) }
}

// MARK: - Estado do Mac

/// Volume, mudo e brilho para o mascote, o grifo do mudo e os sublinhados de nível. Volume e mudo vêm do
/// SystemVolume (avisado pelo CoreAudio); o brilho não avisa quando muda pelas teclas e é lido a cada 1,5 s.
final class PalcoMac {
    static let shared = PalcoMac()
    static let mudou = Notification.Name("io.github.jotage0410.toque.palcoMac")

    private(set) var brilho: CGFloat = 0.6
    var volume: CGFloat { CGFloat(SystemVolume.shared.volume) }
    var mudo: Bool { SystemVolume.shared.muted }
    private var timer: Timer?

    private init() {
        // Criado antes de ouvir: a primeira leitura dele avisa uma mudança (ver CordView.init).
        _ = SystemVolume.shared
        NotificationCenter.default.addObserver(self, selector: #selector(avisar), name: SystemVolume.changed, object: nil)
        if let valor = Self.lerBrilho() { brilho = valor }
        let timer = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in self?.conferirBrilho() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    @objc private func avisar() {
        NotificationCenter.default.post(name: Self.mudou, object: self)
    }

    private func conferirBrilho() {
        guard let valor = Self.lerBrilho(), abs(valor - brilho) > 0.004 else { return }
        brilho = valor
        avisar()
    }

    private typealias LerBrilho = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private static let displayServices: LerBrilho? = {
        guard let handle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY),
              let funcao = dlsym(handle, "DisplayServicesGetBrightness") else { return nil }
        return unsafeBitCast(funcao, to: LerBrilho.self)
    }()

    private static func lerBrilho() -> CGFloat? {
        guard let ler = displayServices else { return nil }
        var count: UInt32 = 0
        var ids = [CGDirectDisplayID](repeating: 0, count: 16)
        var tela = CGMainDisplayID()
        if CGGetActiveDisplayList(16, &ids, &count) == .success,
           let interna = ids.prefix(Int(count)).first(where: { CGDisplayIsBuiltin($0) != 0 }) {
            tela = interna
        }
        var valor: Float = 0
        return ler(tela, &valor) == 0 ? CGFloat(valor) : nil
    }
}

// MARK: - Caminhos SVG

/// Lê o atributo `d` de um caminho SVG (M, L, H, V, C, S, Q, Z, absolutos e relativos).
enum SVGPath {
    private enum Peca {
        case comando(Character)
        case numero(CGFloat)
    }

    static func path(_ d: String) -> CGPath {
        let pecas = pecas(d)
        let p = CGMutablePath()
        var i = 0
        var comando: Character = "M"
        var atual = CGPoint.zero
        var inicio = CGPoint.zero
        var ultimoControle: CGPoint?

        func temNumero() -> Bool {
            guard i < pecas.count, case .numero = pecas[i] else { return false }
            return true
        }
        func n() -> CGFloat {
            guard i < pecas.count, case let .numero(v) = pecas[i] else { return 0 }
            i += 1
            return v
        }
        func ponto(_ relativo: Bool) -> CGPoint {
            let x = n(), y = n()
            return relativo ? CGPoint(x: atual.x + x, y: atual.y + y) : CGPoint(x: x, y: y)
        }

        while i < pecas.count {
            if case let .comando(c) = pecas[i] {
                comando = c
                i += 1
            } else if comando == "Z" || comando == "z" {
                i += 1 // número solto depois de Z: ignora
                continue
            }
            let relativo = comando.isLowercase
            switch Character(comando.uppercased()) {
            case "M":
                atual = ponto(relativo)
                p.move(to: atual)
                inicio = atual
                comando = relativo ? "l" : "L"
                ultimoControle = nil
            case "L":
                atual = ponto(relativo)
                p.addLine(to: atual)
                ultimoControle = nil
            case "H":
                let x = n()
                atual = CGPoint(x: relativo ? atual.x + x : x, y: atual.y)
                p.addLine(to: atual)
                ultimoControle = nil
            case "V":
                let y = n()
                atual = CGPoint(x: atual.x, y: relativo ? atual.y + y : y)
                p.addLine(to: atual)
                ultimoControle = nil
            case "C":
                let c1 = ponto(relativo), c2 = ponto(relativo), fim = ponto(relativo)
                p.addCurve(to: fim, control1: c1, control2: c2)
                ultimoControle = c2
                atual = fim
            case "S":
                let c1 = ultimoControle.map { CGPoint(x: 2 * atual.x - $0.x, y: 2 * atual.y - $0.y) } ?? atual
                let c2 = ponto(relativo), fim = ponto(relativo)
                p.addCurve(to: fim, control1: c1, control2: c2)
                ultimoControle = c2
                atual = fim
            case "Q":
                let c = ponto(relativo), fim = ponto(relativo)
                p.addQuadCurve(to: fim, control: c)
                ultimoControle = nil
                atual = fim
            case "Z":
                p.closeSubpath()
                atual = inicio
                ultimoControle = nil
                if temNumero() { i += 1 }
            default:
                // Comando não tratado (arcos): pula os números dele.
                while temNumero() { i += 1 }
            }
        }
        return p
    }

    private static func pecas(_ d: String) -> [Peca] {
        var saida: [Peca] = []
        var numero = ""
        func fechar() {
            if let v = Double(numero) { saida.append(.numero(CGFloat(v))) }
            numero = ""
        }
        for ch in d {
            if ch.isLetter, ch != "e", ch != "E" {
                fechar()
                saida.append(.comando(ch))
            } else if ch == "-" || ch == "+" {
                if let ultimo = numero.last, ultimo == "e" || ultimo == "E" { numero.append(ch) } else {
                    fechar()
                    numero.append(ch)
                }
            } else if ch == "." {
                if numero.contains(".") { fechar() }
                numero.append(ch)
            } else if ch.isNumber || ch == "e" || ch == "E" {
                numero.append(ch)
            } else {
                fechar()
            }
        }
        fechar()
        return saida
    }
}

// MARK: - O personagem

/// The Palco character: every part in a 234 × 168 box from (14, 28), y down, standing on y 190. The built-in one is
/// the Toque key; a file at `~/Library/Application Support/Toque/palco/character.json` replaces it (docs/themes.md).
/// A part left out is not drawn; a colour left out comes from the theme (ink, characterColor, stampColor).
struct PalcoCharacter {
    static let vazio: CGPath = CGMutablePath()

    var pernaTras = vazio, tenisTras = vazio, rabo = vazio
    var coneSombra = vazio, coneCorpo = vazio, coneBoca = vazio
    var s1 = vazio, s2 = vazio, s3 = vazio
    var corpoSombra = vazio, corpo = vazio, detalhe = vazio
    var olho = vazio, olhoEstrela = vazio, olhoFechado = vazio
    var boca = vazio, bocaGrito = vazio
    var pernaFrente = vazio, tenisFrente = vazio, braco = vazio

    // Pivots (transform-origin) of the parts that turn or scale.
    var oTodo = CGPoint(x: 100, y: 190)
    var oPernaFrente = CGPoint(x: 114, y: 146)
    var oPernaTras = CGPoint(x: 88, y: 146)
    var oBraco = CGPoint(x: 150, y: 116)
    var oCone = CGPoint(x: 150, y: 95)
    var oOlho = CGPoint(x: 99, y: 92)
    var oBocaGrito = CGPoint(x: 99, y: 116)
    var oSom = CGPoint(x: 164, y: 95)

    var contorno: NSColor?
    var rosto: NSColor?
    var corpoCor: NSColor?
    var tenis: NSColor?
    var sons: [NSColor?] = [nil, nil, nil]
    var estrela: NSColor?

    /// The Toque key: a keycap with two eyes, an antenna and sneakers; it shouts with its mouth.
    static let toque: PalcoCharacter = {
        var c = PalcoCharacter()
        c.pernaTras = SVGPath.path("M88 146c-1 9-2 16-3 24")
        c.tenisTras = SVGPath.path("M71 178c0-6 6-9 13-9s14 3 14 9-6 8-14 8-13-2-13-8Z")
        c.rabo = SVGPath.path("M102 52c-2-6 0-11 6-14M110 36c0-.6.4-1 1-1s1 .4 1 1-.4 1-1 1-1-.4-1-1Z")
        c.s1 = CGPath(roundedRect: CGRect(x: 164, y: 72, width: 18, height: 10), cornerWidth: 5, cornerHeight: 5, transform: nil)
        c.s2 = CGPath(roundedRect: CGRect(x: 170, y: 90, width: 18, height: 10), cornerWidth: 5, cornerHeight: 5, transform: nil)
        c.s3 = CGPath(roundedRect: CGRect(x: 164, y: 108, width: 18, height: 10), cornerWidth: 5, cornerHeight: 5, transform: nil)
        c.corpoSombra = CGPath(roundedRect: CGRect(x: 55, y: 59, width: 102, height: 94), cornerWidth: 28, cornerHeight: 28, transform: nil)
        c.corpo = CGPath(roundedRect: CGRect(x: 48, y: 52, width: 102, height: 94), cornerWidth: 28, cornerHeight: 28, transform: nil)
        c.detalhe = CGPath(roundedRect: CGRect(x: 61, y: 62, width: 76, height: 62), cornerWidth: 18, cornerHeight: 18, transform: nil)
        let olhos = CGMutablePath()
        olhos.addEllipse(in: CGRect(x: 79.5, y: 83, width: 13, height: 18))
        olhos.addEllipse(in: CGRect(x: 105.5, y: 83, width: 13, height: 18))
        c.olho = olhos
        c.olhoEstrela = SVGPath.path("M86 82c1.4 5 3.6 7.6 9 9-5.4 1.4-7.6 4-9 9-1.4-5-3.6-7.6-9-9 5.4-1.4 7.6-4 9-9Z"
            + "M112 82c1.4 5 3.6 7.6 9 9-5.4 1.4-7.6 4-9 9-1.4-5-3.6-7.6-9-9 5.4-1.4 7.6-4 9-9Z")
        c.olhoFechado = SVGPath.path("M79 94c4 5 10 5 14 0M105 94c4 5 10 5 14 0")
        c.boca = SVGPath.path("M90 114c4 6 14 6 18 0")
        c.bocaGrito = CGPath(ellipseIn: CGRect(x: 92, y: 107, width: 14, height: 17), transform: nil)
        c.pernaFrente = SVGPath.path("M114 146c1 9 2 16 3 24")
        c.tenisFrente = SVGPath.path("M106 178c0-6 6-9 14-9s14 3 14 9-6 8-14 8-14-2-14-8Z")
        c.braco = SVGPath.path("M150 116c9 3 15 9 17 18")
        return c
    }()

    /// The character for the bar: the user's file when there is one that reads, otherwise the Toque key.
    static var current = toque

    static var fileURL: URL {
        URL(fileURLWithPath: NSString(string: "~/Library/Application Support/Toque/palco/character.json").expandingTildeInPath)
    }

    /// Reads palco/character.json again (called when a preset loads).
    static func reload() {
        current = load(from: fileURL) ?? toque
    }

    static func load(from url: URL) -> PalcoCharacter? {
        guard let data = try? Data(contentsOf: url),
              let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        return PalcoCharacter(json: json)
    }

    init() {}

    /// `{"parts": {...}, "pivots": {...}, "colors": {...}}`: a part is SVG path data (M L H V C S Q Z), an
    /// `{"ellipse": [x, y, w, h]}`, a `{"rect": [x, y, w, h, radius]}` or a list of those.
    init?(json: [String: Any]) {
        guard let parts = json["parts"] as? [String: Any] else { return nil }
        func shape(_ value: Any?) -> CGPath {
            switch value {
            case let d as String:
                return SVGPath.path(d)
            case let list as [Any]:
                let p = CGMutablePath()
                list.forEach { p.addPath(shape($0)) }
                return p
            case let dict as [String: Any]:
                func numbers(_ key: String) -> [CGFloat]? {
                    (dict[key] as? [NSNumber]).map { $0.map { CGFloat(truncating: $0) } }
                }
                if let e = numbers("ellipse"), e.count == 4 {
                    return CGPath(ellipseIn: CGRect(x: e[0], y: e[1], width: e[2], height: e[3]), transform: nil)
                }
                if let r = numbers("rect"), r.count >= 4 {
                    let radius = min(r.count > 4 ? r[4] : 0, min(r[2], r[3]) / 2)
                    return CGPath(roundedRect: CGRect(x: r[0], y: r[1], width: r[2], height: r[3]),
                                  cornerWidth: radius, cornerHeight: radius, transform: nil)
                }
                return Self.vazio
            default:
                return Self.vazio
            }
        }
        pernaTras = shape(parts["backLeg"])
        tenisTras = shape(parts["backShoe"])
        rabo = shape(parts["tail"])
        coneSombra = shape(parts["propShadow"])
        coneCorpo = shape(parts["prop"])
        coneBoca = shape(parts["propMouth"])
        let sound = parts["sound"] as? [Any] ?? []
        s1 = shape(sound.count > 0 ? sound[0] : nil)
        s2 = shape(sound.count > 1 ? sound[1] : nil)
        s3 = shape(sound.count > 2 ? sound[2] : nil)
        corpoSombra = shape(parts["bodyShadow"])
        corpo = shape(parts["body"])
        detalhe = shape(parts["detail"])
        olho = shape(parts["eye"])
        olhoEstrela = shape(parts["eyeStar"])
        olhoFechado = shape(parts["eyeClosed"])
        boca = shape(parts["mouth"])
        bocaGrito = shape(parts["mouthOpen"])
        pernaFrente = shape(parts["frontLeg"])
        tenisFrente = shape(parts["frontShoe"])
        braco = shape(parts["arm"])

        let pivots = json["pivots"] as? [String: Any] ?? [:]
        func pivot(_ key: String, _ fallback: CGPoint) -> CGPoint {
            guard let xy = pivots[key] as? [NSNumber], xy.count == 2 else { return fallback }
            return CGPoint(x: CGFloat(truncating: xy[0]), y: CGFloat(truncating: xy[1]))
        }
        let base = PalcoCharacter()
        oTodo = pivot("whole", base.oTodo)
        oPernaFrente = pivot("frontLeg", base.oPernaFrente)
        oPernaTras = pivot("backLeg", base.oPernaTras)
        oBraco = pivot("arm", base.oBraco)
        oCone = pivot("prop", base.oCone)
        oOlho = pivot("eye", base.oOlho)
        oBocaGrito = pivot("mouthOpen", base.oBocaGrito)
        oSom = pivot("sound", base.oSom)

        let colors = json["colors"] as? [String: Any] ?? [:]
        contorno = (colors["outline"] as? String)?.hexColor
        rosto = (colors["face"] as? String)?.hexColor
        corpoCor = (colors["body"] as? String)?.hexColor
        tenis = (colors["shoes"] as? String)?.hexColor
        estrela = (colors["eyeStar"] as? String)?.hexColor
        let sons = colors["sound"] as? [String] ?? []
        self.sons = (0 ..< 3).map { $0 < sons.count ? sons[$0].hexColor : nil }
    }
}

// MARK: - O mascote

/// O personagem do Palco (viewBox 14 28 234 168), com 23 pt de altura: a tecla do Toque, ou o desenho de
/// palco/character.json. Em camadas para andar e reagir na barra; desenhado direto (`desenhar`) no polegar dos sliders.
final class Boa {
    static let caixa = CGRect(x: 14, y: 28, width: 234, height: 168)
    static let altura: CGFloat = 23
    static let escala = altura / caixa.height
    static let largura: CGFloat = 32

    /// The character being drawn: the Toque key, or the one in palco/character.json.
    static var c: PalcoCharacter { PalcoCharacter.current }
    static var contorno: NSColor { c.contorno ?? Palco.tinta }
    static var corpoCor: NSColor { c.corpoCor ?? Palco.folha }
    static var tenisCor: NSColor { c.tenis ?? Palco.manga }
    static var estrelaCor: NSColor { c.estrela ?? Palco.papel }
    /// Eyes, mouth and the inner ring: the file's "face", else its "outline", else dark ink on a light body and
    /// light ink on a dark one, so the face reads on Palco Night too.
    static var rostoCor: NSColor {
        if let rosto = c.rosto ?? c.contorno { return rosto }
        let escura = Palco.luminancia(Palco.tinta) < Palco.luminancia(Palco.mata) ? Palco.tinta : Palco.mata
        let clara = Palco.luminancia(Palco.tinta) > Palco.luminancia(Palco.papel) ? Palco.tinta : Palco.papel
        return Palco.luminancia(corpoCor) > 0.45 ? escura : clara
    }
    static func somCor(_ i: Int) -> NSColor { c.sons[i] ?? (i == 1 ? Palco.tinta : Palco.manga) }

    enum Olho { case normal, sono, estrela }

    /// Closed eyes in the dark and stars at full brightness, when the character has them; a drawn character
    /// without `eyeClosed` or `eyeStar` keeps its open eyes instead of losing them.
    static func olho(brilho: CGFloat, personagem: PalcoCharacter = c) -> Olho {
        if brilho < 0.2 { return personagem.olhoFechado.isEmpty ? .normal : .sono }
        if brilho > 0.94 { return personagem.olhoEstrela.isEmpty ? .normal : .estrela }
        return .normal
    }

    // De fora para dentro: palco (posição na barra), voo (nascer, ser engolido, cair), vira (olhar para os lados),
    // pulo (pular, pirueta), svg (a escala do viewBox).
    let palco = CALayer()
    let voo = CALayer()
    let vira = CALayer()
    let pulo = CALayer()
    private let svg = CALayer()
    private let todo = Boa.grupo(Boa.c.oTodo)
    private let pernaTras = Boa.grupo(Boa.c.oPernaTras)
    private let pernaFrente = Boa.grupo(Boa.c.oPernaFrente)
    private let braco = Boa.grupo(Boa.c.oBraco)
    private let cone = Boa.grupo(Boa.c.oCone)
    private let som = Boa.grupo(Boa.c.oSom)
    private let olhoGrupo = Boa.grupo(Boa.c.oOlho)
    private let s1 = Boa.forma(Boa.c.s1, fill: Boa.somCor(0))
    private let s2 = Boa.forma(Boa.c.s2, fill: Boa.somCor(1))
    private let s3 = Boa.forma(Boa.c.s3, fill: Boa.somCor(2))
    private let olhoEstrela = Boa.forma(Boa.c.olhoEstrela, fill: Boa.estrelaCor, stroke: Boa.rostoCor, largura: 5)
    private let olhoFechado = Boa.traco(Boa.c.olhoFechado, cor: Boa.rostoCor)
    private let boca = Boa.traco(Boa.c.boca, cor: Boa.rostoCor)
    private let bocaGrito = Boa.grupo(Boa.c.oBocaGrito)

    private(set) var esquerda = false
    private var sono = false
    private var falando = false
    private var gritando = false
    private var somVisivel: [Bool] = [true, true, true]

    init() {
        let caixaPalco = CGRect(x: 0, y: 0, width: Self.largura, height: Self.altura)
        palco.bounds = caixaPalco
        palco.anchorPoint = CGPoint(x: 0.5, y: 0)
        for (camada, ancora) in [(voo, CGPoint(x: 0.5, y: 1)), (vira, CGPoint(x: 0.5, y: 0.5)), (pulo, CGPoint(x: 0.5, y: 1))] {
            camada.bounds = caixaPalco
            camada.anchorPoint = ancora
            camada.position = CGPoint(x: caixaPalco.width * ancora.x, y: caixaPalco.height * ancora.y)
        }
        palco.addSublayer(voo)
        voo.addSublayer(vira)
        vira.addSublayer(pulo)
        svg.bounds = Self.caixa
        svg.anchorPoint = .zero
        svg.position = CGPoint(x: (Self.largura - Self.caixa.width * Self.escala) / 2, y: 0)
        svg.transform = CATransform3DMakeScale(Self.escala, Self.escala, 1)
        pulo.addSublayer(svg)
        svg.addSublayer(todo)

        pernaTras.addSublayer(Self.traco(Boa.c.pernaTras))
        pernaTras.addSublayer(Self.forma(Boa.c.tenisTras, fill: Boa.tenisCor, stroke: Boa.contorno, largura: 7))
        todo.addSublayer(pernaTras)
        todo.addSublayer(Self.traco(Boa.c.rabo))
        cone.addSublayer(Self.forma(Boa.c.coneSombra, fill: Boa.contorno))
        cone.addSublayer(Self.forma(Boa.c.coneCorpo, fill: Boa.corpoCor, stroke: Boa.contorno, largura: 8))
        cone.addSublayer(Self.forma(Boa.c.coneBoca, fill: Boa.contorno))
        [s1, s2, s3].forEach { som.addSublayer($0) }
        cone.addSublayer(som)
        todo.addSublayer(cone)
        todo.addSublayer(Self.forma(Boa.c.corpoSombra, fill: Boa.contorno))
        todo.addSublayer(Self.forma(Boa.c.corpo, fill: Boa.corpoCor, stroke: Boa.contorno, largura: 8))
        todo.addSublayer(Self.forma(Boa.c.detalhe, stroke: Boa.rostoCor.withAlphaComponent(0.2), largura: 5))
        olhoGrupo.addSublayer(Self.forma(Boa.c.olho, fill: Boa.rostoCor))
        todo.addSublayer(olhoGrupo)
        olhoEstrela.opacity = 0
        olhoFechado.opacity = 0
        todo.addSublayer(olhoEstrela)
        todo.addSublayer(olhoFechado)
        todo.addSublayer(boca)
        bocaGrito.addSublayer(Self.forma(Boa.c.bocaGrito, fill: Boa.rostoCor))
        bocaGrito.opacity = 0
        todo.addSublayer(bocaGrito)
        pernaFrente.addSublayer(Self.traco(Boa.c.pernaFrente))
        pernaFrente.addSublayer(Self.forma(Boa.c.tenisFrente, fill: Boa.tenisCor, stroke: Boa.contorno, largura: 7))
        todo.addSublayer(pernaFrente)
        braco.addSublayer(Self.traco(Boa.c.braco))
        todo.addSublayer(braco)
    }

    /// Uma camada do tamanho do viewBox que gira e escala em torno de `origem`, como um <g> com transform-origin.
    private static func grupo(_ origem: CGPoint) -> CALayer {
        let l = CALayer()
        l.bounds = caixa
        l.anchorPoint = CGPoint(x: (origem.x - caixa.minX) / caixa.width, y: (origem.y - caixa.minY) / caixa.height)
        l.position = origem
        l.contentsScale = 2
        return l
    }

    private static func forma(_ caminho: CGPath, fill: NSColor? = nil, stroke: NSColor? = nil, largura: CGFloat = 0) -> CAShapeLayer {
        let s = CAShapeLayer()
        s.bounds = caixa
        s.position = CGPoint(x: caixa.midX, y: caixa.midY)
        s.path = caminho
        s.fillColor = fill?.cgColor
        s.strokeColor = stroke?.cgColor
        s.lineWidth = largura
        s.lineCap = .round
        s.lineJoin = .round
        s.contentsScale = 2
        return s
    }

    private static func traco(_ caminho: CGPath, cor: NSColor = Boa.contorno) -> CAShapeLayer {
        forma(caminho, stroke: cor, largura: 9)
    }

    // MARK: Estados

    /// Os laços que nunca param: respirar e piscar. Reinstalados quando a barra volta à tela.
    func instalarLacos() {
        respirar()
        guard !Palco.reduzMovimento else { return }
        olhoGrupo.add(Palco.quadros([Palco.tf(), Palco.tf(), Palco.tf(sy: 0.12), Palco.tf(), Palco.tf()],
                                    [0, 0.91, 0.94, 0.97, 1], dur: 4.3).repetindo(), forKey: "pisca")
    }

    private func respirar() {
        guard !Palco.reduzMovimento else { todo.removeAnimation(forKey: "todo"); return }
        todo.add(Palco.quadros([Palco.tf(), Palco.tf(sx: 1.02, sy: 0.975), Palco.tf()], [0, 0.5, 1],
                               dur: sono ? 4.6 : 2.8, curva: CAMediaTimingFunction(name: .easeInEaseOut)).repetindo(), forKey: "todo")
    }

    /// Volume nas marcas de som; mudo derruba o adereço (cone); volume alto abre a boca; brilho baixo fecha o
    /// olho e no máximo vira estrela.
    func estado(volume: CGFloat, mudo: Bool, brilho: CGFloat, mostraSom: Bool = true) {
        let nivel = volume < 0.04 ? 0 : volume < 0.4 ? 1 : volume < 0.75 ? 2 : 3
        let visiveis = mudo || !mostraSom ? [false, false, false] : [nivel >= 2, nivel >= 1, nivel >= 3]
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.2)
        for (camada, ver) in zip([s1, s2, s3], visiveis) {
            camada.opacity = ver ? 1 : 0
        }
        CATransaction.commit()
        somVisivel = visiveis
        s2.fillColor = Boa.somCor(1).cgColor

        let alvoCone = Palco.tf(graus: mudo ? 26 : 0)
        if !CATransform3DEqualToTransform(cone.transform, alvoCone) {
            let atual = cone.presentation()?.transform ?? cone.transform
            sem { cone.transform = alvoCone }
            cone.add(Palco.mola("transform", de: NSValue(caTransform3D: atual), para: NSValue(caTransform3D: alvoCone)), forKey: "cone")
        }

        gritando = volume > 0.9 && !mudo
        atualizarBoca()

        let olho = Boa.olho(brilho: brilho)
        sem {
            olhoGrupo.opacity = olho == .normal ? 1 : 0
            olhoFechado.opacity = olho == .sono ? 1 : 0
            olhoEstrela.opacity = olho == .estrela ? 1 : 0
        }
        if (olho == .sono) != sono {
            sono = olho == .sono
            if todo.animation(forKey: "andar") == nil { respirar() }
        }
    }

    var dormindo: Bool { sono }

    private func atualizarBoca() {
        let aberta = gritando || falando
        sem {
            boca.opacity = aberta ? 0 : 1
            bocaGrito.opacity = aberta ? 1 : 0
        }
    }

    // MARK: Gestos

    func olhar(esquerda: Bool, animado: Bool = true) {
        guard esquerda != self.esquerda || !animado else {
            return
        }
        self.esquerda = esquerda
        let alvo = Palco.tf(sx: esquerda ? -1 : 1)
        let atual = vira.presentation()?.transform ?? vira.transform
        sem { vira.transform = alvo }
        if animado && !Palco.reduzMovimento {
            vira.add(Palco.mola("transform", de: NSValue(caTransform3D: atual), para: NSValue(caTransform3D: alvo), rigidez: 360, amortecimento: 17), forKey: "vira")
        }
    }

    func andando(_ sim: Bool) {
        if sim && !Palco.reduzMovimento {
            func passo(_ de: CGFloat, _ para: CGFloat) -> CABasicAnimation {
                let a = CABasicAnimation(keyPath: "transform")
                a.fromValue = NSValue(caTransform3D: Palco.tf(graus: de))
                a.toValue = NSValue(caTransform3D: Palco.tf(graus: para))
                a.duration = 0.26
                a.autoreverses = true
                a.repeatCount = .infinity
                a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                return a
            }
            pernaFrente.add(passo(-24, 24), forKey: "passo")
            pernaTras.add(passo(24, -24), forKey: "passo")
            let balanco = CABasicAnimation(keyPath: "transform")
            balanco.fromValue = NSValue(caTransform3D: Palco.tf())
            balanco.toValue = NSValue(caTransform3D: Palco.tf(0, -6))
            balanco.duration = 0.13
            balanco.autoreverses = true
            balanco.repeatCount = .infinity
            balanco.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            todo.removeAnimation(forKey: "todo")
            todo.add(balanco, forKey: "andar")
        } else {
            pernaFrente.removeAnimation(forKey: "passo")
            pernaTras.removeAnimation(forKey: "passo")
            todo.removeAnimation(forKey: "andar")
            respirar()
        }
    }

    /// Achata, sobe, cai e achata de novo (d-pula, 0,5 s).
    func pular() {
        guard !Palco.reduzMovimento else { return }
        pulo.add(Palco.quadros([Palco.tf(), Palco.tf(sx: 1.12, sy: 0.86), Palco.tf(0, -7, sx: 0.94, sy: 1.08), Palco.tf(sx: 1.1, sy: 0.9), Palco.tf()],
                               [0, 0.14, 0.42, 0.72, 1], dur: 0.5, curva: Palco.pulo), forKey: "pulo")
    }

    /// Uma volta inteira no ar, girando em torno da barriga (g-pirueta, 0,72 s). O giro vai na camada `vira`, que
    /// gira pelo meio do corpo e soma ao lado para onde ele olha; o salto e o achatado vão no `pulo`.
    func pirueta() {
        guard !Palco.reduzMovimento else { return }
        let tempos: [Double] = [0, 0.15, 0.45, 0.75, 1]
        pulo.add(Palco.quadros([Palco.tf(), Palco.tf(sx: 1.12, sy: 0.86), Palco.tf(0, -6), Palco.tf(sx: 1.08, sy: 0.92), Palco.tf()],
                               tempos, dur: 0.72, curva: Palco.pulo), forKey: "pulo")
        let giro = Palco.quadros("transform.rotation.z", [0, 0, -CGFloat.pi, -2 * CGFloat.pi, -2 * CGFloat.pi], tempos, dur: 0.72, curva: Palco.pulo)
        giro.isAdditive = true
        vira.add(giro, forKey: "pirueta")
    }

    /// As marcas de som saem do personagem (d-grito, 0,42 s).
    func gritar() {
        guard !Palco.reduzMovimento else { return }
        let ida = CATransform3DConcat(CATransform3DMakeTranslation(-10, 0, 0), CATransform3DMakeScale(0.4, 0.4, 1))
        let pico = CATransform3DConcat(CATransform3DMakeTranslation(10, 0, 0), CATransform3DMakeScale(1.35, 1.35, 1))
        som.add(Palco.quadros([ida, pico, Palco.tf()], [0, 0.5, 1], dur: 0.42, curva: Palco.suave), forKey: "grito")
        for (camada, ver) in zip([s1, s2, s3], somVisivel) {
            camada.add(Palco.quadros("opacity", [1, 1, ver ? 1 : 0], [0, 0.5, 1], dur: 0.42, curva: Palco.suave), forKey: "grito")
        }
    }

    /// Esc: balança a cabeça, confuso (d-confuso, 0,5 s).
    func confuso() {
        guard !Palco.reduzMovimento else { return }
        todo.add(Palco.quadros([Palco.tf(), Palco.tf(graus: -14), Palco.tf(graus: 8), Palco.tf()], [0, 0.3, 0.65, 1], dur: 0.5,
                               curva: CAMediaTimingFunction(name: .easeInEaseOut)), forKey: "confuso")
    }

    /// Siri: mexe a boca enquanto o dedo está no botão.
    func falar(_ sim: Bool) {
        falando = sim
        atualizarBoca()
        if sim && !Palco.reduzMovimento {
            let a = CABasicAnimation(keyPath: "transform")
            a.fromValue = NSValue(caTransform3D: Palco.tf(sy: 0.4))
            a.toValue = NSValue(caTransform3D: Palco.tf(sy: 1.1))
            a.duration = 0.16
            a.autoreverses = true
            a.repeatCount = .infinity
            bocaGrito.add(a, forKey: "fala")
        } else {
            bocaGrito.removeAnimation(forKey: "fala")
        }
    }

    func acenar(_ sim: Bool) {
        if sim && !Palco.reduzMovimento {
            let a = CABasicAnimation(keyPath: "transform")
            a.fromValue = NSValue(caTransform3D: Palco.tf())
            a.toValue = NSValue(caTransform3D: Palco.tf(graus: -40))
            a.duration = 0.18
            a.autoreverses = true
            a.repeatCount = .infinity
            a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            braco.add(a, forKey: "aceno")
        } else {
            braco.removeAnimation(forKey: "aceno")
        }
    }

    // MARK: Entrar e sair da barra

    func limparVoo() {
        voo.removeAllAnimations()
        pulo.removeAllAnimations()
    }

    /// Nasce do balão: cresce de nada com mola (d-nasce).
    func nascer() {
        limparVoo()
        guard !Palco.reduzMovimento else { return }
        voo.add(Palco.mola("transform", de: NSValue(caTransform3D: Palco.tf(sx: 0.001, sy: 0.001)), para: NSValue(caTransform3D: Palco.tf()),
                           rigidez: 420, amortecimento: 18), forKey: "voo")
    }

    /// Cai do alto e quica de volta (f-cai), depois de `atraso`.
    func cair(atraso: Double) {
        limparVoo()
        guard !Palco.reduzMovimento else { return }
        voo.add(Palco.cair(inicio: CACurrentMediaTime() + atraso), forKey: "voo")
    }

    /// Pula no balão, que fica `ate` pontos à esquerda: encolhe até sumir (g-engolido, 0,22 s).
    func engolir(ate: CGFloat) {
        limparVoo()
        let a = Palco.quadros([Palco.tf(), Palco.tf(ate * 0.45, -7, sx: 0.85, sy: 0.85), Palco.tf(ate, -3, sx: 0.001, sy: 0.001)],
                              [0, 0.4, 1], dur: 0.22, curva: CAMediaTimingFunction(controlPoints: 0.5, 0, 0.9, 0.5), segurar: true)
        voo.add(a, forKey: "voo")
    }

    // MARK: Desenho (polegar dos sliders)

    struct Pose {
        var passo: CGFloat = 0
        var somVisivel: [Bool] = [true, true, true]
        var mudo = false
        var boca = false
        var olho: Olho = .normal
    }

    /// Desenha o mascote com `ctx` já nas coordenadas do viewBox, com y para baixo.
    static func desenhar(_ ctx: CGContext, pose: Pose) {
        let mata = Boa.contorno.cgColor
        let rosto = Boa.rostoCor
        func traco(_ p: CGPath, _ cor: CGColor? = nil) {
            ctx.addPath(p)
            ctx.setStrokeColor(cor ?? mata)
            ctx.setLineWidth(9)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.strokePath()
        }
        func preencher(_ p: CGPath, _ cor: NSColor, contorno: CGFloat = 0, borda: CGColor? = nil) {
            ctx.addPath(p)
            ctx.setFillColor(cor.cgColor)
            ctx.fillPath()
            guard contorno > 0 else { return }
            ctx.addPath(p)
            ctx.setStrokeColor(borda ?? mata)
            ctx.setLineWidth(contorno)
            ctx.setLineJoin(.round)
            ctx.strokePath()
        }
        func girar(_ o: CGPoint, _ graus: CGFloat, _ desenho: () -> Void) {
            ctx.saveGState()
            ctx.translateBy(x: o.x, y: o.y)
            ctx.rotate(by: graus * .pi / 180)
            ctx.translateBy(x: -o.x, y: -o.y)
            desenho()
            ctx.restoreGState()
        }
        girar(Boa.c.oPernaTras, -pose.passo) {
            traco(Boa.c.pernaTras)
            preencher(Boa.c.tenisTras, Boa.tenisCor, contorno: 7)
        }
        traco(Boa.c.rabo)
        girar(Boa.c.oCone, pose.mudo ? 26 : 0) {
            preencher(Boa.c.coneSombra, Boa.contorno)
            preencher(Boa.c.coneCorpo, Boa.corpoCor, contorno: 8)
            preencher(Boa.c.coneBoca, Boa.contorno)
            if !pose.mudo {
                for (caminho, cor, ver) in zip3([Boa.c.s1, Boa.c.s2, Boa.c.s3], [Boa.somCor(0), Boa.somCor(1), Boa.somCor(2)], pose.somVisivel) where ver {
                    preencher(caminho, cor)
                }
            }
        }
        preencher(Boa.c.corpoSombra, Boa.contorno)
        preencher(Boa.c.corpo, Boa.corpoCor, contorno: 8)
        ctx.addPath(Boa.c.detalhe)
        ctx.setStrokeColor(rosto.withAlphaComponent(0.2).cgColor)
        ctx.setLineWidth(5)
        ctx.strokePath()
        switch pose.olho {
        case .normal: preencher(Boa.c.olho, rosto)
        case .sono: traco(Boa.c.olhoFechado, rosto.cgColor)
        case .estrela: preencher(Boa.c.olhoEstrela, Boa.estrelaCor, contorno: 5, borda: rosto.cgColor)
        }
        if pose.boca { preencher(Boa.c.bocaGrito, rosto) } else { traco(Boa.c.boca, rosto.cgColor) }
        girar(Boa.c.oPernaFrente, pose.passo) {
            traco(Boa.c.pernaFrente)
            preencher(Boa.c.tenisFrente, Boa.tenisCor, contorno: 7)
        }
        traco(Boa.c.braco)
    }

    private func sem(_ mudanca: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        mudanca()
        CATransaction.commit()
    }
}

private func zip3<A, B, C>(_ a: [A], _ b: [B], _ c: [C]) -> [(A, B, C)] {
    (0 ..< min(a.count, b.count, c.count)).map { (a[$0], b[$0], c[$0]) }
}

private extension CAAnimation {
    func repetindo() -> Self {
        repeatCount = .infinity
        fillMode = .removed
        isRemovedOnCompletion = true
        return self
    }
}

// MARK: - O palco

/// "type": "palco". Ocupa o meio livre da barra principal, como a corda da Elástica.
final class PalcoBarItem: NSCustomTouchBarItem {
    init(identifier: NSTouchBarItem.Identifier, name: PalcoName = PalcoName()) {
        super.init(identifier: identifier)
        view = PalcoView(frame: NSRect(x: 0, y: 0, width: 300, height: TouchBarMetrics.height), name: name)
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// The name on the Palco: `{"type": "palco", "title": "shiplog.dev", "highlight": "log", "dim": ".dev"}`.
/// The highlight is the first match of `highlight` in the title, the dimmed part the last match of `dim` that does
/// not overlap it; a part that is not in the title is left out. Offsets count characters as they are drawn.
struct PalcoName: Equatable {
    static let defaultTitle = "toque"

    let letters: [Character]
    let highlight: Range<Int>?
    let dim: Range<Int>?

    init(title: String? = nil, highlight: String? = nil, dim: String? = nil) {
        let text = title.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 } ?? Self.defaultTitle
        let letters = Array(text)
        self.letters = letters
        let marked = highlight.flatMap { Self.ranges(of: $0, in: letters).first }
        self.highlight = marked
        self.dim = dim.flatMap { Self.ranges(of: $0, in: letters).last { range in marked.map { !$0.overlaps(range) } ?? true } }
    }

    private static func ranges(of part: String, in letters: [Character]) -> [Range<Int>] {
        let needle = Array(part)
        guard !needle.isEmpty, needle.count <= letters.count else { return [] }
        return (0 ... letters.count - needle.count).compactMap { start in
            Array(letters[start ..< start + needle.count]) == needle ? start ..< start + needle.count : nil
        }
    }
}

final class PalcoView: NSView {
    /// As coordenadas do ateliê: o nome a 10 pt da borda, o mascote em pé a 5,2 pt do topo, y para baixo.
    private static let xNome: CGFloat = 10
    private static let topoBoa: CGFloat = 5.2
    private static let ciclo: TimeInterval = 6.5

    private let palco = CALayer()
    private let marca = CALayer()
    private var letras: [CALayer] = []
    private var centros: [CGFloat] = []
    private let grifo = CAShapeLayer()
    private let mascara = CALayer()
    private var larguraNome: CGFloat = 0
    private var larguraGrifo: CGFloat = 0
    private let boa = Boa()
    private let nome: PalcoName

    private enum Estado { case normal, escondido, mergulhou, engolido, caindo }
    private var estado = Estado.normal
    private var x: CGFloat = 0
    private var caminhada: DispatchWorkItem?
    private var aoChegar: (() -> Void)?
    private var ocupado = false
    private var proximaBrincadeira = Date.distantPast
    private var ultimoToque = Date.distantPast
    private var agendados: [DispatchWorkItem] = []
    private var lacos: [Timer] = []
    private var posicionado = false

    init(frame frameRect: NSRect, name: PalcoName = PalcoName()) {
        nome = name
        super.init(frame: frameRect)
        wantsLayer = true
        setContentHuggingPriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        setContentCompressionResistancePriority(NSLayoutConstraint.Priority(1), for: .horizontal)
        widthAnchor.constraint(greaterThanOrEqualToConstant: 200).isActive = true

        palco.isGeometryFlipped = true
        layer?.addSublayer(palco)
        montarNome()
        palco.addSublayer(marca)
        palco.addSublayer(boa.palco)

        _ = PalcoMac.shared
        NotificationCenter.default.addObserver(self, selector: #selector(humor), name: PalcoMac.mudou, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(toque(_:)), name: TouchBarMotion.elasticaNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(troca(_:)), name: TouchBarMotion.palcoNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(aviso(_:)), name: Integrations.toastNotification, object: nil)

        let grito = Timer(timeInterval: Self.ciclo, repeats: true) { [weak self] _ in self?.cicloDoNome() }
        let brincar = Timer(timeInterval: 0.3, repeats: true) { [weak self] _ in self?.brincar() }
        [grito, brincar].forEach { RunLoop.main.add($0, forMode: .common) }
        lacos = [grito, brincar]
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        lacos.forEach { $0.invalidate() }
        agendados.forEach { $0.cancel() }
        caminhada?.cancel()
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: TouchBarMetrics.height)
    }

    override func layout() {
        super.layout()
        sem {
            palco.frame = bounds
            marca.position = CGPoint(x: Self.xNome + larguraNome / 2, y: (TouchBarMetrics.height - 19) / 2 - 1 + 19)
        }
        if !posicionado, bounds.width > 0 {
            posicionado = true
            x = inicioLivre + 40
        }
        x = min(fimLivre, x)
        posicionar()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else { return }
        boa.instalarLacos()
        humor()
    }

    // MARK: O nome

    private var fimDoNome: CGFloat { Self.xNome + larguraNome }
    private var inicioLivre: CGFloat { fimDoNome + 24 }
    private var fimLivre: CGFloat { max(inicioLivre, bounds.width - 22) }
    private var centroDoNome: CGFloat { Self.xNome + larguraNome / 2 }

    /// O nome, uma camada por letra (cada uma cai, pula e quica sozinha), na Bricolage 800 de 19 pt com
    /// letter-spacing -0,045 em, como as letras soltas do ateliê. A parte grifada leva o respiro do grifo dos dois
    /// lados e a cor da mata; a apagada fica a meia opacidade.
    private func montarNome() {
        let fonte = Palco.bricolage(19) as CTFont
        let subida = CTFontGetAscent(fonte), descida = CTFontGetDescent(fonte)
        let linhaDeBase = (19 - (subida + descida)) / 2 + subida
        let espaco: CGFloat = -0.045 * 19
        var cx: CGFloat = 0
        var inicioBoa: CGFloat = 0
        var fimBoa: CGFloat = 0
        let grifado = nome.highlight
        func fechaGrifo() { cx += 2; fimBoa = cx; cx += 0.5 }
        for (k, ch) in nome.letters.enumerated() {
            if k == grifado?.lowerBound { inicioBoa = cx; cx += 2.5 } // margem e respiro do grifo antes da parte grifada
            if k == grifado?.upperBound { fechaGrifo() }
            // Laid out by Core Text, so a letter the font lacks (accents, CJK) comes from a fallback font.
            let (forma, avanco) = Self.desenhoDaLetra(ch, fonte: fonte, linhaDeBase: linhaDeBase)
            let w = max(0, avanco + espaco)
            let caixa = CALayer()
            caixa.bounds = CGRect(x: 0, y: 0, width: w, height: 19)
            caixa.anchorPoint = CGPoint(x: 0.5, y: 1)
            caixa.position = CGPoint(x: cx + w / 2, y: 19)
            let desenho = CAShapeLayer()
            desenho.path = forma
            desenho.frame = caixa.bounds
            desenho.contentsScale = 2
            desenho.fillColor = (grifado?.contains(k) == true ? Palco.mata : Palco.tinta).cgColor
            if nome.dim?.contains(k) == true { desenho.opacity = 0.5 }
            caixa.addSublayer(desenho)
            letras.append(caixa)
            centros.append(Self.xNome + cx + w / 2)
            cx += w
        }
        if grifado?.upperBound == nome.letters.count { fechaGrifo() }
        larguraNome = cx
        guard grifado != nil else {
            // No highlight: no marker behind the name (the waves still run through the letters).
            larguraGrifo = 0
            grifo.isHidden = true
            marca.bounds = CGRect(x: 0, y: 0, width: larguraNome, height: 19)
            marca.anchorPoint = CGPoint(x: 0.5, y: 1)
            letras.forEach { marca.addSublayer($0) }
            return
        }

        // O grifo atrás do "boa": 1 pt além do respiro de cada lado, de 1 pt abaixo do topo a 3 pt abaixo da caixa.
        larguraGrifo = fimBoa + 1 - (inicioBoa)
        let h: CGFloat = 21
        let traco = CGMutablePath()
        traco.move(to: CGPoint(x: 0, y: 0.12 * h))
        traco.addLine(to: CGPoint(x: larguraGrifo, y: 0))
        traco.addLine(to: CGPoint(x: 0.985 * larguraGrifo, y: 0.86 * h))
        traco.addLine(to: CGPoint(x: 0.01 * larguraGrifo, y: h))
        traco.closeSubpath()
        grifo.path = traco
        grifo.fillColor = Palco.amarelo.cgColor
        grifo.frame = CGRect(x: inicioBoa, y: 1, width: larguraGrifo, height: h)
        grifo.contentsScale = 2
        mascara.backgroundColor = NSColor.black.cgColor
        mascara.anchorPoint = CGPoint(x: 0, y: 0.5)
        mascara.bounds = CGRect(x: 0, y: 0, width: larguraGrifo, height: h)
        mascara.position = CGPoint(x: 0, y: h / 2)
        grifo.mask = mascara

        marca.bounds = CGRect(x: 0, y: 0, width: larguraNome, height: 19)
        marca.anchorPoint = CGPoint(x: 0.5, y: 1)
        marca.addSublayer(grifo)
        letras.forEach { marca.addSublayer($0) }
    }

    /// The outline of one letter (y down, on the baseline) and its advance, with Core Text's font fallback.
    private static func desenhoDaLetra(_ letra: Character, fonte: CTFont, linhaDeBase: CGFloat) -> (CGPath, CGFloat) {
        let texto = NSAttributedString(string: String(letra), attributes: [NSAttributedString.Key(kCTFontAttributeName as String): fonte])
        let linha = CTLineCreateWithAttributedString(texto)
        let forma = CGMutablePath()
        let corridas = CTLineGetGlyphRuns(linha) as? [CTRun] ?? []
        for corrida in corridas {
            let atributos = CTRunGetAttributes(corrida) as NSDictionary
            let fonteDaCorrida = atributos[kCTFontAttributeName as String].map { $0 as! CTFont } ?? fonte
            let n = CTRunGetGlyphCount(corrida)
            var glifos = [CGGlyph](repeating: 0, count: n)
            var posicoes = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(corrida, CFRange(location: 0, length: n), &glifos)
            CTRunGetPositions(corrida, CFRange(location: 0, length: n), &posicoes)
            for (glifo, posicao) in zip(glifos, posicoes) {
                var vira = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: posicao.x, ty: linhaDeBase - posicao.y)
                if let contorno = CTFontCreatePathForGlyph(fonteDaCorrida, glifo, &vira) { forma.addPath(contorno) }
            }
        }
        let avanco = CGFloat(CTLineGetTypographicBounds(linha, nil, nil, nil))
        return (forma, avanco)
    }

    /// Entrada: as letras caem e quicam uma depois da outra e o grifo passa por trás do "boa".
    private func nomeCai() {
        guard !Palco.reduzMovimento else { return }
        let agora = CACurrentMediaTime()
        for (k, letra) in letras.enumerated() {
            letra.add(Palco.cair(inicio: agora + 0.24 + Double(k) * 0.032), forKey: "letra")
        }
        guard larguraGrifo > 0 else { return }
        let largura = Palco.quadros("bounds.size.width", [0, larguraGrifo], [0, 1], dur: 0.42,
                                    curva: CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1), inicio: agora + 0.82)
        mascara.add(largura, forKey: "grifo")
    }

    /// O ciclo: a onda de geleia entra pelas letras a partir do lado do mascote e o grifo sai pela direita e se
    /// redesenha.
    private func onda() {
        guard !Palco.reduzMovimento else { return }
        let agora = CACurrentMediaTime()
        let valores = [Palco.tf(), Palco.tf(0, -3.5, sx: 0.92, sy: 1.12), Palco.tf(sx: 1.12, sy: 0.86), Palco.tf(0, -1, sx: 0.97, sy: 1.04),
                       Palco.tf(sx: 1.02, sy: 0.98), Palco.tf()]
        for (k, letra) in letras.enumerated() {
            letra.add(Palco.quadros(valores, [0, 0.22, 0.48, 0.66, 0.84, 1], dur: 0.62,
                                    inicio: agora + Double(letras.count - 1 - k) * 0.04), forKey: "letra")
        }
        let w = larguraGrifo
        guard w > 0 else { return }
        let sai = CAMediaTimingFunction(controlPoints: 0.6, 0, 0.8, 0.3)
        let volta = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1)
        let linear = CAMediaTimingFunction(name: .linear)
        let posicao = Palco.quadros("position.x", [0, w, 0, 0], [0, 0.28, 0.281, 1], dur: 0.95, curvas: [sai, linear, volta], inicio: agora + 0.17)
        let largura = Palco.quadros("bounds.size.width", [w, 0, 0, w], [0, 0.28, 0.281, 1], dur: 0.95, curvas: [sai, linear, volta], inicio: agora + 0.17)
        mascara.add(posicao, forKey: "grifoX")
        mascara.add(largura, forKey: "grifo")
    }

    /// Quando o mascote passa por cima do nome, cada letra quica na hora em que ele chega nela.
    private func passarPeloNome(de: CGFloat, para: CGFloat, dur: Double) {
        guard !Palco.reduzMovimento else { return }
        let agora = CACurrentMediaTime()
        let valores = [Palco.tf(), Palco.tf(0, -3, sx: 0.9, sy: 1.12), Palco.tf(sx: 1.12, sy: 0.86), Palco.tf()]
        for (letra, cx) in zip(letras, centros) where (cx - de) * (cx - para) <= 0 {
            let f = Double(abs(cx - de) / max(1, abs(para - de)))
            let t = f < 0.5 ? sqrt(f / 2) : 1 - sqrt((1 - f) / 2) // inverso da curva da caminhada
            letra.add(Palco.quadros(valores, [0, 0.3, 0.62, 1], dur: 0.38, curva: Palco.easeOut, inicio: agora + t * dur), forKey: "letra")
        }
    }

    /// A onda de um toque chegando ao nome (a mesma dos botões vizinhos).
    private func ondaNoNome(distancia d: CGFloat) {
        guard !Palco.reduzMovimento else { return }
        let a = 1 / (1 + 0.55 * d)
        let valores = [Palco.tf(), Palco.tf(0, 2.6 * a, sx: 1 + 0.06 * a, sy: 1 - 0.12 * a), Palco.tf(0, -1.4 * a, sx: 1 - 0.03 * a, sy: 1 + 0.05 * a), Palco.tf()]
        marca.add(Palco.quadros(valores, [0, 0.3, 0.62, 1], dur: 0.46, curva: Palco.easeOut, inicio: CACurrentMediaTime() + Double(d) * 0.042), forKey: "onda")
    }

    // MARK: O mascote

    private var naBarra: Bool { estado == .normal && window != nil }

    private func posicionar() {
        sem { boa.palco.position = CGPoint(x: x, y: Self.topoBoa) }
    }

    private func andar(ate alvo: CGFloat, msPorPx: Double = 2.2, dur: Double? = nil, aoChegar: (() -> Void)? = nil) {
        parar()
        let de = x
        guard abs(alvo - de) >= 2 else {
            x = alvo
            posicionar()
            aoChegar?()
            return
        }
        boa.olhar(esquerda: alvo < de)
        boa.andando(true)
        let duracao = dur ?? (Double(abs(alvo - de)) * msPorPx + 120) / 1000
        x = alvo
        posicionar()
        let anim = CABasicAnimation(keyPath: "position.x")
        anim.fromValue = de
        anim.toValue = alvo
        anim.duration = duracao
        anim.timingFunction = Palco.andar
        boa.palco.add(anim, forKey: "andar")
        self.aoChegar = aoChegar
        let fim = DispatchWorkItem { [weak self] in self?.chegou() }
        caminhada = fim
        DispatchQueue.main.asyncAfter(deadline: .now() + duracao, execute: fim)
    }

    private func chegou() {
        caminhada = nil
        boa.andando(false)
        let depois = aoChegar
        aoChegar = nil
        depois?()
    }

    // MARK: Balão: o mascote fala (toque://toast, Claude terminou...)

    private var balao: CALayer?

    @objc private func aviso(_ nota: Notification) {
        guard let texto = nota.userInfo?["text"] as? String, !texto.isEmpty else { return }
        let segundos = nota.userInfo?["seconds"] as? Double ?? 4
        DispatchQueue.main.async { [weak self] in self?.dizer(texto, por: segundos) }
    }

    /// Para, grita e mostra um balão ao lado (do lado com mais espaço), que some depois de `segundos`.
    private func dizer(_ texto: String, por segundos: Double) {
        guard naBarra else { return }
        parar()
        ultimoToque = Date()
        balao?.removeFromSuperlayer()
        let fonte = Palco.bricolage(12, peso: 700)
        let atributos: [NSAttributedString.Key: Any] = [.font: fonte, .foregroundColor: Palco.mata]
        var frase = texto.replacingOccurrences(of: "\n", with: " ")
        let espacoDireita = bounds.width - (x + 20) - 6
        let espacoEsquerda = x - 20 - 6
        let paraDireita = espacoDireita >= min(espacoEsquerda, 160) || espacoDireita > espacoEsquerda
        let limite = max(60, min(320, paraDireita ? espacoDireita : espacoEsquerda)) - 22
        while (frase as NSString).size(withAttributes: atributos).width > limite, frase.count > 2 {
            frase = String(frase.dropLast(2)) + "…"
        }
        let largura = ceil((frase as NSString).size(withAttributes: atributos).width) + 22
        let altura: CGFloat = 21
        let imagem = NSImage(size: NSSize(width: largura, height: altura), flipped: false) { _ in
            let corpo = NSRect(x: paraDireita ? 6 : 1, y: 1.5, width: largura - 7, height: altura - 3)
            let forma = NSBezierPath(roundedRect: corpo, xRadius: 8, yRadius: 8)
            // O bico aponta para o mascote.
            let bico = NSBezierPath()
            if paraDireita {
                bico.move(to: NSPoint(x: 7, y: altura / 2 + 3.5)); bico.line(to: NSPoint(x: 0.5, y: altura / 2 - 1)); bico.line(to: NSPoint(x: 7, y: altura / 2 - 3.5))
            } else {
                bico.move(to: NSPoint(x: largura - 7, y: altura / 2 + 3.5)); bico.line(to: NSPoint(x: largura - 0.5, y: altura / 2 - 1)); bico.line(to: NSPoint(x: largura - 7, y: altura / 2 - 3.5))
            }
            NSColor.white.setFill()
            forma.fill()
            bico.fill()
            Palco.mata.setStroke()
            forma.lineWidth = 1.5
            forma.stroke()
            bico.lineWidth = 1.5
            bico.stroke()
            NSColor.white.setFill()
            NSRect(x: paraDireita ? 5.5 : largura - 8.5, y: altura / 2 - 2.6, width: 3, height: 5.2).fill()
            let tamanho = (frase as NSString).size(withAttributes: atributos)
            (frase as NSString).draw(at: NSPoint(x: corpo.minX + (corpo.width - tamanho.width) / 2, y: (altura - tamanho.height) / 2), withAttributes: atributos)
            return true
        }
        let camada = CALayer()
        camada.contents = imagem
        camada.contentsScale = 2
        camada.bounds = CGRect(x: 0, y: 0, width: largura, height: altura)
        camada.anchorPoint = CGPoint(x: paraDireita ? 0 : 1, y: 0.5)
        sem { camada.position = CGPoint(x: paraDireita ? x + 17 : x - 17, y: 14) }
        palco.addSublayer(camada)
        balao = camada
        boa.olhar(esquerda: !paraDireita)
        boa.gritar()
        if !Palco.reduzMovimento {
            camada.add(Palco.mola("transform.scale", de: 0.2, para: 1, rigidez: 420, amortecimento: 18), forKey: "entra")
        }
        depois(segundos) { [weak self, weak camada] in
            guard let camada = camada else { return }
            CATransaction.begin()
            CATransaction.setCompletionBlock { camada.removeFromSuperlayer() }
            let some = CABasicAnimation(keyPath: "opacity")
            some.fromValue = 1
            some.toValue = 0
            some.duration = 0.25
            camada.opacity = 0
            camada.add(some, forKey: "sai")
            CATransaction.commit()
            if self?.balao === camada { self?.balao = nil }
        }
    }

    /// Para onde estiver (um toque interrompe a caminhada) e conclui o que esperava a chegada.
    private func parar() {
        guard let fim = caminhada else { return }
        fim.cancel()
        x = boa.palco.presentation()?.position.x ?? x
        boa.palco.removeAnimation(forKey: "andar")
        posicionar()
        chegou()
    }

    /// A cada 6,5 s: ele vira para o nome e grita; a onda entra pelas letras do lado dele.
    private func cicloDoNome() {
        guard window != nil, !Palco.poupar, !Palco.reduzMovimento, Date().timeIntervalSince(ultimoToque) > 1.5 else { return }
        gritarONome()
    }

    private func gritarONome() {
        let livre = naBarra && caminhada == nil && !ocupado
        if livre {
            boa.olhar(esquerda: true)
            boa.gritar()
        }
        let longe = Double(max(0, x - fimDoNome))
        depois(livre ? 0.1 + longe * 0.0005 : 0) { [weak self] in self?.onda() }
    }

    /// À toa: anda pela barra, olha em volta, pula, acena, dá pirueta ou só fica. Dorme no escuro.
    private func brincar() {
        guard window != nil, !ocupado, caminhada == nil, naBarra, Date() > proximaBrincadeira,
              Date().timeIntervalSince(ultimoToque) > 2.5, !boa.dormindo, !Palco.reduzMovimento, !Palco.poupar else { return }
        ocupado = true
        let pronto: () -> Void = { [weak self] in
            self?.ocupado = false
            self?.proximaBrincadeira = Date().addingTimeInterval(1.6 + Double.random(in: 0 ... 2.4))
        }
        let sorteio = Double.random(in: 0 ..< 100)
        switch sorteio {
        case ..<44:
            andar(ate: CGFloat.random(in: inicioLivre ... fimLivre), aoChegar: pronto)
        case ..<58:
            for (i, lado) in [true, false, true, false].enumerated() {
                depois(Double(i) * 0.38) { [weak self] in self?.boa.olhar(esquerda: lado) }
            }
            depois(1.52, pronto)
        case ..<70:
            boa.pular()
            depois(0.52, pronto)
        case ..<81:
            boa.acenar(true)
            depois(0.95) { [weak self] in
                self?.boa.acenar(false)
                pronto()
            }
        case ..<89:
            boa.pirueta()
            depois(0.74, pronto)
        default:
            depois(1.4, pronto)
        }
    }

    // MARK: Avisos

    @objc private func humor() {
        let mac = PalcoMac.shared
        boa.estado(volume: mac.volume, mudo: mac.mudo, brilho: mac.brilho)
    }

    /// Um botão da barra foi tocado: a onda chega ao nome; o mascote vira para lá, pula e grita (confuso no esc,
    /// falando na Siri enquanto o dedo está no botão).
    @objc private func toque(_ nota: Notification) {
        guard let raiz = nota.object as? NSView, isDescendant(of: raiz), let xRaiz = nota.userInfo?["x"] as? CGFloat else { return }
        let papel = nota.userInfo?["role"] as? String
        guard nota.userInfo?["down"] as? Bool ?? true else {
            if papel == "siri" { boa.falar(false) }
            return
        }
        ultimoToque = Date()
        let xLocal = convert(NSPoint(x: xRaiz, y: 0), from: raiz).x
        let d = abs(centroDoNome - xLocal) / 72
        if d <= 9 { ondaNoNome(distancia: d) }
        guard papel != "simbolo", estado == .normal else { return }
        parar()
        boa.olhar(esquerda: xLocal < x)
        boa.pular()
        switch papel {
        case "esc": boa.confuso()
        case "siri": boa.falar(true)
        default: boa.gritar()
        }
    }

    /// Trocas de barra: entrar (o mascote nasce do balão e atravessa o nome), volta de um submenu (cai do alto),
    /// ida para um submenu e saída (corre até o símbolo e pula no balão, e o nome é puxado junto).
    @objc private func troca(_ nota: Notification) {
        guard let raiz = nota.object as? NSView, isDescendant(of: raiz), let modo = nota.userInfo?["modo"] as? String else { return }
        agendados.forEach { $0.cancel() }
        agendados.removeAll()
        ocupado = false
        switch modo {
        case "entrar":
            entrar()
        case "volta":
            voltar()
        case "ida":
            parar()
            estado = .mergulhou
        case "sair":
            let xSimbolo = (nota.userInfo?["x"] as? CGFloat).map { convert(NSPoint(x: $0, y: 0), from: raiz).x } ?? -40
            sair(paraOSimbolo: xSimbolo)
        default:
            break
        }
    }

    private func entrar() {
        parar()
        marca.removeAllAnimations()
        letras.forEach { $0.removeAllAnimations() }
        mascara.removeAllAnimations()
        boa.limparVoo()
        estado = .escondido
        sem { boa.palco.isHidden = true }
        x = Self.xNome
        posicionar()
        boa.olhar(esquerda: false, animado: false)
        humor()
        nomeCai()
        ocupado = true
        depois(0.42) { [weak self] in
            guard let self = self else { return }
            self.estado = .normal
            self.sem { self.boa.palco.isHidden = false }
            self.boa.nascer()
        }
        depois(1.15) { [weak self] in
            guard let self = self else { return }
            let alvo = min(self.fimLivre, self.inicioLivre + 40)
            let dur = (Double(alvo - self.x) * 1.5 + 120) / 1000
            self.passarPeloNome(de: self.x, para: alvo, dur: dur)
            self.andar(ate: alvo, dur: dur) { [weak self] in
                self?.boa.pular()
                self?.depois(0.42) { [weak self] in
                    self?.ocupado = false
                    self?.gritarONome()
                }
            }
        }
    }

    private func voltar() {
        marca.removeAllAnimations()
        boa.limparVoo()
        sem { boa.palco.isHidden = false }
        x = min(fimLivre, max(inicioLivre, x))
        posicionar()
        estado = .caindo
        boa.cair(atraso: 0.2)
        depois(1.1) { [weak self] in self?.estado = .normal }
    }

    private func sair(paraOSimbolo xSimbolo: CGFloat) {
        passarPeloNome(de: x, para: Self.xNome, dur: 0.26)
        andar(ate: Self.xNome, dur: 0.26) { [weak self] in
            guard let self = self else { return }
            self.estado = .engolido
            self.boa.engolir(ate: xSimbolo - self.x)
        }
        guard !Palco.reduzMovimento else { return }
        // O nome é puxado pelo símbolo depois que o mascote foi engolido (f-puxado), como os botões.
        let distancia = Double(abs(centroDoNome - xSimbolo) / 72)
        let puxa = Palco.quadros([Palco.tf(), Palco.tf(6, sx: 0.92), Palco.tf(xSimbolo - centroDoNome, sx: 0.25)], [0, 0.28, 1], dur: 0.34,
                                 curva: CAMediaTimingFunction(controlPoints: 0.6, 0, 0.9, 0.35),
                                 inicio: CACurrentMediaTime() + 0.47 + distancia * 0.016, segurar: true)
        let some = Palco.quadros("opacity", [1, 1, 0], [0, 0.28, 1], dur: 0.34, inicio: puxa.beginTime, segurar: true)
        marca.add(puxa, forKey: "puxa")
        marca.add(some, forKey: "some")
    }

    private func depois(_ segundos: Double, _ tarefa: @escaping () -> Void) {
        let item = DispatchWorkItem(block: tarefa)
        agendados.append(item)
        if agendados.count > 40 { agendados.removeFirst(agendados.count - 40) }
        DispatchQueue.main.asyncAfter(deadline: .now() + segundos, execute: item)
    }

    private func sem(_ mudanca: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        mudanca()
        CATransaction.commit()
    }
}
