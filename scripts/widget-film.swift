// Used by widget-film.sh.
import AppKit
import ImageIO
import ScoreDeckCore
import ScoreDeckUI
import SwiftUI
import UniformTypeIdentifiers
import WidgetKit

extension EnvironmentValues { @Entry var drawnFamily = WidgetFamily.systemSmall }
let sizes: [WidgetFamily: CGSize] = [.systemSmall: .init(width: 164, height: 164), .systemMedium: .init(width: 344, height: 164), .systemLarge: .init(width: 344, height: 344)]
@MainActor func tile(_ entry: ScoresEntry, _ family: WidgetFamily, _ dark: Bool, _ view: some View) -> some View {
    let size = sizes[family]!, skin = Skin(style: entry.style, theme: entry.theme)
    return view.modifier(Skinned(look: skin)).environment(\.drawnFamily, family).padding(16).frame(width: size.width, height: size.height)
        .background { skin.ground }.clipShape(.rect(cornerRadius: 22)).containerShape(.rect(cornerRadius: 22)).environment(\.colorScheme, dark ? .dark : .light).compositingGroup().shadow(color: .black.opacity(0.25), radius: 10, y: 5)
}
let data = Scores.read(), now = Date.now, out = CommandLine.arguments[1]
@MainActor func team(_ id: String, _ s: WidgetStyle, _ d: AppData) -> ScoresEntry { let c = ChooseTeam(); c.style = s; c.theme = .auto; c.team = FollowedThing(id); return TeamScores().entries(c, d, at: [now])[0] }
@MainActor func count(_ g: CountdownGoal, _ id: String, _ s: WidgetStyle) -> ScoresEntry { let c = ChooseCountdown(); c.style = s; c.theme = .auto; c.goal = g; c.team = FollowedThing(id); return Countdowns().entries(c, data, at: [now])[0] }
@MainActor func rank(_ s: WidgetStyle) -> ScoresEntry { let c = ChooseRankings(); c.style = s; c.theme = .auto; return Rankings().entry(c) }
/// India's next match, as if it were being played.
var playing = data
let next = Board(data, now: now).matches(of: Catalogue.entry("cricket/india")!).first { Board(data, now: now).isNext($0) }!.id
for (key, list) in playing.seriesMatches {
    var m = list.value
    for i in m.indices where m[i].id == next {
        m[i].start = now - 7200; m[i].started = true; m[i].status = "India need 43 runs in 28 balls"
        m[i].innings = try! JSONDecoder().decode([Innings].self, from: Data(#"[{"teamIndex":1,"runs":229,"wickets":10,"overs":48.2},{"teamIndex":0,"runs":187,"wickets":4,"overs":45.2}]"#.utf8))
    }
    playing.seriesMatches[key] = Cached(m, at: now - 5)
}
@MainActor func scene(_ s: WidgetStyle, _ dark: Bool, _ name: String) -> CGImage {
    let live = team("cricket/india", s, playing), ranks = rank(s), match = count(.match, "cricket/india", s), cup = count(.tournament, "cricket/india", s), nation = team("football/nation/germany", s, data)
    let sky = dark ? [Color(hex: "1C1136"), Color(hex: "43289A"), Color(hex: "8A4C9E")] : [Color(hex: "8FB4E3"), Color(hex: "C7B8EC"), Color(hex: "F3C6A5")]
    let view = VStack(spacing: 16) {
        HStack(spacing: 16) { tile(live, .systemMedium, dark, TeamView(entry: live)); tile(match, .systemSmall, dark, CountdownView(entry: match)) }
        HStack(spacing: 16) { tile(cup, .systemSmall, dark, CountdownView(entry: cup)); tile(ranks, .systemMedium, dark, RankingsBoard(entry: ranks)) }
        HStack(spacing: 16) { tile(nation, .systemSmall, dark, TeamView(entry: nation)); tile(nation, .systemMedium, dark, TeamView(entry: nation)) }
        Text("\(name), \(dark ? "night" : "day")").font(.system(size: 17, weight: .bold)).foregroundStyle(dark ? .white : Color(hex: "2A1745"))
    }.padding(24).background(LinearGradient(colors: sky, startPoint: .top, endPoint: .bottom))
    let r = ImageRenderer(content: view); r.scale = 1.5
    return r.cgImage!
}
@MainActor func mix(_ a: CGImage, _ b: CGImage, _ amount: Double) -> CGImage {
    let c = CGContext(data: nil, width: a.width, height: a.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let all = CGRect(x: 0, y: 0, width: a.width, height: a.height); c.draw(a, in: all); c.setAlpha(amount); c.draw(b, in: all); return c.makeImage()!
}
let scenes = [(WidgetStyle.standard, "Default"), (.classic, "Classic"), (.retro, "Retro"), (.minimal, "Minimal")].flatMap { s, n in [false, true].map { scene(s, $0, n) } }
var frames: [(CGImage, Double)] = []
for (i, image) in scenes.enumerated() { frames.append((image, 1.7)); let after = scenes[(i + 1) % scenes.count]; for step in 1...2 { frames.append((mix(image, after, Double(step) / 3), 0.07)) } }
let film = CGImageDestinationCreateWithURL(URL(filePath: out) as CFURL, UTType.gif.identifier as CFString, frames.count, nil)!
CGImageDestinationSetProperties(film, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
for (image, time) in frames { CGImageDestinationAddImage(film, image, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFUnclampedDelayTime: time, kCGImagePropertyGIFDelayTime: time]] as CFDictionary) }
CGImageDestinationFinalize(film)
