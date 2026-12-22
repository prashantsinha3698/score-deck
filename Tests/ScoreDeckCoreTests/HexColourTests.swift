import Testing
@testable import ScoreDeckCore

@Suite struct HexColourTests {
    @Test func readsACodeWithItsTransparency() throws {
        let clear = try #require(HexColour(" #17101f66 "))
        #expect(clear.rgb == "17101F" && abs((clear.alpha ?? 0) - 0.4) < 0.001)
        #expect(HexColour("FF8800")?.alpha == nil)
        #expect(HexColour("#f80") == HexColour("FF8800"))
        #expect(HexColour("#f800")?.alpha == 0)
    }
    @Test func refusesWhatIsNotACode() { for text in ["", "#", "12345", "1234567", "#GG0000", "#12345678A", "１２３４５６", "red"] { #expect(HexColour(text) == nil, "\(text)") } }
    @Test func writesTheSameCodeItReads() {
        for alpha in 0...255 { let code = HexColour.code("17101F", alpha: Double(alpha) / 255); #expect(HexColour.code("17101F", alpha: HexColour(code)?.alpha ?? -1) == code) }
        #expect(HexColour.code("17101F", alpha: 0.4) == "#17101F66" && HexColour.code("FFFFFF", alpha: 2) == "#FFFFFFFF")
    }
    @Test func knowsWhichWordsSuitAColour() { #expect(HexColour("17101F")!.isDark && HexColour("6A3FC8")!.isDark && !HexColour("F8F6FB")!.isDark && !HexColour("FFB73B")!.isDark) }
}
