import ScoreDeckCore
import ScoreDeckUI
import SwiftUI

/// A row of tabs with a pill that slides to the chosen one.
struct PageTabs<Value: Hashable>: View {
    struct Item: Identifiable {
        let value: Value
        let title: String
        var symbol: String?
        var colour: Color = Theme.accent
        /// A small number after the title. Zero is not shown.
        var count = 0
        var id: Value { value }
    }
    let items: [Item]
    @Binding var selection: Value
    /// Share the whole width equally.
    var fills = false
    @Namespace private var pill
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        HStack(spacing: 2) {
            ForEach(items) { item in
                let isOn = item.value == selection
                Button { withAnimation(still ? nil : .spring(duration: 0.35, bounce: 0.25)) { selection = item.value } } label: {
                    HStack(spacing: 6) {
                        if let symbol = item.symbol { Image(systemName: symbol).symbolEffect(.bounce, value: still ? false : isOn).foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(item.colour)) }
                        Text(item.title).fontWeight(isOn ? .semibold : .regular).lineLimit(1)
                        if item.count > 0 {
                            Text("\(item.count)").font(.caption2.weight(.bold)).monospacedDigit().padding(.horizontal, 5).padding(.vertical, 1)
                                .background(isOn ? AnyShapeStyle(.white.opacity(0.25)) : AnyShapeStyle(item.colour.opacity(0.16)), in: .capsule).contentTransition(.numericText())
                        }
                    }
                    .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                    .padding(.horizontal, 14).padding(.vertical, 6).frame(maxWidth: fills ? .infinity : nil)
                    .background { if isOn { Capsule().fill(item.colour.mix(with: .black, by: 0.18).gradient).matchedGeometryEffect(id: "pill", in: pill) } }
                    .contentShape(.capsule)
                }
                .buttonStyle(.plain).pointerStyle(.link).accessibilityAddTraits(isOn ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(3).background(Theme.card, in: .capsule).overlay { Capsule().strokeBorder(Theme.line) }
        .accessibilityElement(children: .contain)
    }
}

/// A section that folds away under its heading.
struct Fold<Heading: View, Extra: View, Content: View>: View {
    @Binding var isOpen: Bool
    @ViewBuilder var heading: Heading
    /// Buttons at the end of the heading that work without opening the section.
    @ViewBuilder var extra: Extra
    @ViewBuilder var content: Content
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button { withAnimation(still ? nil : .snappy(duration: 0.28)) { isOpen.toggle() } } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(.secondary).rotationEffect(.degrees(isOpen ? 90 : 0)).frame(width: 12)
                        HStack(spacing: 10) { heading }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain).pointerStyle(.link).accessibilityValue(isOpen ? "Open" : "Closed")
                extra
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background(hovering ? AnyShapeStyle(.quaternary.opacity(0.5)) : AnyShapeStyle(.clear)).onHover { hovering = $0 }
            if isOpen { Divider(); content.padding(12).frame(maxWidth: .infinity, alignment: .leading).transition(.opacity) }
        }
        .background(Theme.card).clipShape(.rect(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line) }
    }
}

extension Fold where Extra == EmptyView {
    init(isOpen: Binding<Bool>, @ViewBuilder heading: () -> Heading, @ViewBuilder content: () -> Content) { self.init(isOpen: isOpen, heading: heading, extra: { EmptyView() }, content: content) }
}

/// Opening one section closes the last, so a list never grows long again.
extension Binding where Value == String? {
    func opens(_ id: String) -> Binding<Bool> { Binding<Bool>(get: { wrappedValue == id }, set: { wrappedValue = $0 ? id : nil }) }
}
