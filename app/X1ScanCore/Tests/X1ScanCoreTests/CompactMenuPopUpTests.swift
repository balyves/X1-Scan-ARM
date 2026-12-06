// SPDX-License-Identifier: MIT
import Testing
@testable import X1ScanCore

/// The brand › film menu (lot 4, step C): when it is rebuilt and what is ticked.
@MainActor
struct CompactMenuPopUpTests {
    typealias Menu = CompactMenuPopUp<String>

    static let entries: [Menu.Entry] = [
        .item("None", ""), .separator,
        .submenu("BRAND", [.item("Film A", "a"), .item("Film B", "b")]),
        .submenu("OTHER", [.item("Film C", "c")]),
        .separator, .action("Import…") {},
    ]

    @Test func signatureFollowsTheEntriesAndTheChoice() {
        let a: [String?] = Menu.signature(of: Self.entries, selection: "a")
        #expect(a == ["None", nil, ">BRAND", "✓Film A", "Film B", "<", ">OTHER", "Film C", "<", nil, "!Import…"])
        #expect(Menu.signature(of: Self.entries, selection: "c") != a, "another choice: rebuilt with its tick")
        let more: [Menu.Entry] = Self.entries + [.item("Film D", "d")]
        #expect(Menu.signature(of: more, selection: "a") != a, "a preset imported: rebuilt")
        #expect(Menu.signature(of: Self.entries, selection: "a") == a, "the same: kept")
    }

    @Test func aToggleTickedRebuildsTheMenu() {
        let off: [Menu.Entry] = [.toggle("All", false) {}]
        let on: [Menu.Entry] = [.toggle("All", true) {}]
        #expect(Menu.signature(of: off, selection: nil) == ["!All"])
        #expect(Menu.signature(of: on, selection: nil) == ["!✓All"])
    }

    @Test func aSubmenuHoldingTheChoiceIsFound() {
        let brand: [Menu.Entry] = [.item("Film A", "a"), .submenu("Inner", [.item("Film Z", "z")])]
        #expect(Menu.contains("a", in: brand))
        #expect(Menu.contains("z", in: brand), "nested")
        #expect(!Menu.contains("c", in: brand))
        #expect(!Menu.contains(nil, in: brand))
        #expect(!Menu.contains("x", in: [.separator, .action("Import…") {}]))
    }
}
