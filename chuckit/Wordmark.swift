// RFO2 — Wordmark.swift
// RFO2 — Shared visual branding and crisp light Apple/Google palette for the app screens.
// RFO2 — The wordmark is composed from text, so it scales with the requested font
// RFO2 — size and keeps the chuck/it color treatment consistent.
// RFO2 — See DEVELOPMENT.md for the full workflow and file map.

import SwiftUI

enum ChuckItPalette {
    // Crisp light porcelain canvas and pure elevated surfaces
    static let titlebar = Color(red: 0.980, green: 0.984, blue: 0.990)
    static let surround = Color(red: 0.961, green: 0.966, blue: 0.975)
    static let dropArea = Color.white
    static let surfaceMuted = Color(red: 0.935, green: 0.943, blue: 0.958)

    // Borders & dividers
    static let hairline = Color.black.opacity(0.075)
    static let hairlineStrong = Color.black.opacity(0.13)

    // Refined accessible ink hierarchy
    static let inkPrimary = Color(red: 0.11, green: 0.125, blue: 0.16)
    static let inkSecondary = Color(red: 0.39, green: 0.425, blue: 0.49)
    static let inkTertiary = Color(red: 0.56, green: 0.59, blue: 0.65)

    // Brand & semantic accents
    static let brandRed = Color(red: 0.89, green: 0.21, blue: 0.20)
    static let brandRedSoft = Color(red: 0.89, green: 0.21, blue: 0.20).opacity(0.09)
    static let mascotBlue = Color(red: 0.08, green: 0.45, blue: 0.95)
    static let mascotBlueSoft = Color(red: 0.08, green: 0.45, blue: 0.95).opacity(0.09)
    static let successGreen = Color(red: 0.10, green: 0.60, blue: 0.34)
    static let successGreenSoft = Color(red: 0.10, green: 0.60, blue: 0.34).opacity(0.10)
    static let warningAmber = Color(red: 0.84, green: 0.46, blue: 0.04)
    static let warningAmberSoft = Color(red: 0.84, green: 0.46, blue: 0.04).opacity(0.10)
}

struct ChuckItWordmark: View {
    let size: CGFloat
    let weight: Font.Weight

    var body: some View {
        var word = AttributedString("chuckit")
        word.foregroundColor = ChuckItPalette.inkPrimary
        if let range = word.range(of: "it") {
            word[range].foregroundColor = ChuckItPalette.brandRed
        }
        return Text(word)
            .font(.system(size: size, weight: weight, design: .rounded))
            .tracking(-0.3)
    }
}
