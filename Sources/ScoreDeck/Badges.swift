import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

extension Store {
    func badge(_ team: CricketTeam) -> Badge { Badge(team) }
    func badge(_ row: CricketRow) -> Badge { Badge(cricketer: row.team, image: row.image) }
    func badge(_ team: FootballTeam) -> Badge { Badge(team) }
    func badge(_ entry: CatalogueEntry) -> Badge { Badge(entry) }

    /// Sources spell names differently ("Hulkenberg", "Hülkenberg"), so compare plain surnames.
    func driver(_ name: String) -> F1Driver? {
        func plain(_ text: String) -> String { text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil) }
        return data.f1Drivers?.value.first { plain(name).hasSuffix(plain($0.surname)) && !$0.surname.isEmpty }
    }
}

struct TeamBadge: View {
    let badge: Badge
    let short: String
    var size: CGFloat = 22
    var body: some View {
        Group {
            if let url = badge.url, let image = ImageStore.shared.image(url) {
                switch badge {
                case .flag:
                    Image(nsImage: image).resizable().scaledToFill().frame(width: size, height: size * 0.74)
                        .clipShape(.rect(cornerRadius: size * 0.14))
                        .overlay { RoundedRectangle(cornerRadius: size * 0.14).strokeBorder(.primary.opacity(0.14), lineWidth: 0.5) }
                case .tile(_, let colour):
                    Image(nsImage: image).resizable().scaledToFit().padding(size * 0.14).frame(width: size, height: size)
                        .background(Color(hex: colour).gradient, in: .rect(cornerRadius: size * 0.26))
                        .overlay { RoundedRectangle(cornerRadius: size * 0.26).strokeBorder(.primary.opacity(0.12), lineWidth: 0.5) }
                default: Image(nsImage: image).resizable().scaledToFit().clipShape(.rect(cornerRadius: Catalogue.isSquare(url) ? size * 0.26 : 0))
                }
            } else if let url = badge.url, !ImageStore.shared.isMissing(url) { Circle().fill(.quaternary.opacity(0.5)).padding(size * 0.1) }
            else { Shield(short, size: size) }
        }
        .frame(width: size, height: size)
        .loads(badge.url)
        .accessibilityHidden(true)
    }
}

/// A player's photo, or their initials or number when there is none.
struct Portrait: View {
    let url: URL?
    let fallback: String
    var colour: Color = .secondary
    var size: CGFloat = 30
    var body: some View {
        ZStack {
            Circle().fill(colour.opacity(0.22).gradient)
            if let url, let image = ImageStore.shared.image(url) {
                Image(nsImage: image).resizable().scaledToFill().frame(width: size, height: size, alignment: .top)
            } else {
                Text(fallback).font(.system(size: size * 0.36, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size).clipShape(.circle)
        .loads(url)
        .accessibilityHidden(true)
    }
    static func initials(_ name: String) -> String { name.split(separator: " ").compactMap(\.first).map(String.init).reduce("") { ($0.prefix(1)) + $1 } }
}

/// A shirt in the club's colour with the player's number on it.
struct Shirt: View {
    let number: String
    let colour: String
    let size: CGFloat
    var body: some View {
        let cloth = Color(hex: colour), isPale = Self.isPale(colour)
        ShirtShape().fill(cloth.gradient)
            .overlay { ShirtShape().stroke(isPale ? Theme.plum.opacity(0.45) : .white.opacity(0.7), lineWidth: max(0.75, size * 0.03)) }
            .overlay { Text(number).font(.system(size: size * 0.4, weight: .heavy, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5).foregroundStyle(isPale ? Theme.plum : .white).frame(width: size * 0.56).offset(y: size * 0.05) }
            .frame(width: size, height: size)
            .accessibilityElement(children: .ignore).accessibilityLabel(number.isEmpty ? "" : "Number \(number)")
    }
    static func isPale(_ hex: String) -> Bool {
        let value = UInt32(hex, radix: 16) ?? 0x888888, parts = [value >> 16 & 255, value >> 8 & 255, value & 255].map { Double($0) / 255 }
        return parts[0] * 0.3 + parts[1] * 0.59 + parts[2] * 0.11 > 0.62
    }
}

private struct ShirtShape: Shape {
    func path(in box: CGRect) -> Path {
        func at(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: box.minX + box.width * x, y: box.minY + box.height * y) }
        var path = Path()
        path.move(to: at(0.34, 0.08)); path.addQuadCurve(to: at(0.66, 0.08), control: at(0.5, 0.24))
        for point in [at(0.8, 0.13), at(0.99, 0.36), at(0.84, 0.5), at(0.77, 0.42), at(0.77, 0.94), at(0.23, 0.94), at(0.23, 0.42), at(0.16, 0.5), at(0.01, 0.36), at(0.2, 0.13)] { path.addLine(to: point) }
        path.closeSubpath()
        return path
    }
}

extension View {
    fileprivate func loads(_ url: URL?) -> some View {
        onAppear { if let url { ImageStore.shared.load(url) } }
            .onChange(of: url) { _, new in if let new { ImageStore.shared.load(new) } }
    }
}
