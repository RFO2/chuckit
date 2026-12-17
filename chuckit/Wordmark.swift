// RFO2 — Wordmark.swift
// RFO2 — Shared visual branding, 5 selectable Studio Themes (led by App Muncher), and adaptive palette.
// RFO2 — The wordmark is composed from text, so it scales with the requested font
// RFO2 — size and keeps the chuck/it color treatment consistent across themes.
// RFO2 — See DEVELOPMENT.md for the full workflow and file map.

import SwiftUI

enum ChuckTheme: String, CaseIterable, Identifiable {
    case appMuncher = "App Muncher"
    case classicStudio = "Classic Studio"
    case midnightAlley = "Midnight Alley"
    case warmPaper = "Warm Paper"
    case mintClean = "Mint Clean"

    static let defaultsKey = "chuckitTheme"

    var id: String { rawValue }

    // RFO2 — Dark studio themes share dark chrome, deep cards, and luminous accent washes.
    var isDark: Bool {
        self == .appMuncher || self == .midnightAlley
    }

    var colorScheme: ColorScheme {
        isDark ? .dark : .light
    }

    var swatchColor: Color {
        switch self {
        case .appMuncher: Color(red: 0.065, green: 0.088, blue: 0.150)
        case .classicStudio: Color(red: 0.961, green: 0.966, blue: 0.975)
        case .midnightAlley: Color(red: 0.11, green: 0.12, blue: 0.15)
        case .warmPaper: Color(red: 0.975, green: 0.958, blue: 0.925)
        case .mintClean: Color(red: 0.935, green: 0.972, blue: 0.955)
        }
    }

    static var current: ChuckTheme {
        let raw = UserDefaults.standard.string(forKey: defaultsKey) ?? ""
        return ChuckTheme(rawValue: raw) ?? .appMuncher
    }
}

enum ChuckItPalette {
    static var titlebar: Color {
        switch ChuckTheme.current {
        case .appMuncher: Color(red: 0.062, green: 0.080, blue: 0.132)
        case .classicStudio: Color(red: 0.980, green: 0.984, blue: 0.990)
        case .midnightAlley: Color(red: 0.10, green: 0.11, blue: 0.135)
        case .warmPaper: Color(red: 0.984, green: 0.972, blue: 0.946)
        case .mintClean: Color(red: 0.955, green: 0.982, blue: 0.970)
        }
    }

    static var surround: Color {
        switch ChuckTheme.current {
        case .appMuncher: Color(red: 0.048, green: 0.064, blue: 0.110)
        case .classicStudio: Color(red: 0.961, green: 0.966, blue: 0.975)
        case .midnightAlley: Color(red: 0.085, green: 0.095, blue: 0.118)
        case .warmPaper: Color(red: 0.966, green: 0.948, blue: 0.916)
        case .mintClean: Color(red: 0.928, green: 0.966, blue: 0.950)
        }
    }

    static var dropArea: Color {
        switch ChuckTheme.current {
        case .appMuncher: Color(red: 0.086, green: 0.112, blue: 0.178)
        case .classicStudio: Color.white
        case .midnightAlley: Color(red: 0.135, green: 0.148, blue: 0.180)
        case .warmPaper: Color(red: 0.996, green: 0.990, blue: 0.976)
        case .mintClean: Color(red: 0.988, green: 0.998, blue: 0.994)
        }
    }

    // RFO2 — Illuminated drop surface when the user drags an app bundle over Chuck.
    static var dropTargeted: Color {
        switch ChuckTheme.current {
        case .appMuncher: Color(red: 0.105, green: 0.158, blue: 0.268)
        case .midnightAlley: Color(red: 0.150, green: 0.185, blue: 0.255)
        case .classicStudio: Color(red: 0.955, green: 0.980, blue: 1.0)
        case .warmPaper: Color(red: 0.990, green: 0.972, blue: 0.942)
        case .mintClean: Color(red: 0.940, green: 0.988, blue: 0.974)
        }
    }

    static var surfaceMuted: Color {
        switch ChuckTheme.current {
        case .appMuncher: Color(red: 0.130, green: 0.162, blue: 0.244)
        case .classicStudio: Color(red: 0.935, green: 0.943, blue: 0.958)
        case .midnightAlley: Color(red: 0.185, green: 0.200, blue: 0.240)
        case .warmPaper: Color(red: 0.932, green: 0.908, blue: 0.870)
        case .mintClean: Color(red: 0.878, green: 0.938, blue: 0.912)
        }
    }

    // RFO2 — Adaptive elevated pill & control surface so secondary controls look crisp in dark and light themes.
    static var controlSurface: Color {
        switch ChuckTheme.current {
        case .appMuncher: Color(red: 0.148, green: 0.186, blue: 0.280)
        case .midnightAlley: Color(red: 0.205, green: 0.222, blue: 0.268)
        case .classicStudio, .warmPaper, .mintClean: Color.white
        }
    }

    static var controlHover: Color {
        switch ChuckTheme.current {
        case .appMuncher: Color(red: 0.184, green: 0.228, blue: 0.336)
        case .midnightAlley: Color(red: 0.245, green: 0.265, blue: 0.315)
        case .classicStudio, .warmPaper, .mintClean: Color(red: 0.982, green: 0.986, blue: 0.994)
        }
    }

    static var hairline: Color {
        switch ChuckTheme.current {
        case .appMuncher: Color(red: 0.45, green: 0.68, blue: 1.0).opacity(0.16)
        case .midnightAlley: Color.white.opacity(0.11)
        case .classicStudio, .warmPaper, .mintClean: Color.black.opacity(0.075)
        }
    }

    static var hairlineStrong: Color {
        switch ChuckTheme.current {
        case .appMuncher: Color(red: 0.45, green: 0.72, blue: 1.0).opacity(0.30)
        case .midnightAlley: Color.white.opacity(0.20)
        case .classicStudio, .warmPaper, .mintClean: Color.black.opacity(0.13)
        }
    }

    static var inkPrimary: Color {
        switch ChuckTheme.current {
        case .appMuncher: Color(red: 0.96, green: 0.975, blue: 1.0)
        case .classicStudio: Color(red: 0.11, green: 0.125, blue: 0.16)
        case .midnightAlley: Color(red: 0.95, green: 0.96, blue: 0.98)
        case .warmPaper: Color(red: 0.16, green: 0.13, blue: 0.11)
        case .mintClean: Color(red: 0.08, green: 0.18, blue: 0.15)
        }
    }

    static var inkSecondary: Color {
        switch ChuckTheme.current {
        case .appMuncher: Color(red: 0.66, green: 0.74, blue: 0.86)
        case .classicStudio: Color(red: 0.39, green: 0.425, blue: 0.49)
        case .midnightAlley: Color(red: 0.67, green: 0.71, blue: 0.78)
        case .warmPaper: Color(red: 0.44, green: 0.39, blue: 0.35)
        case .mintClean: Color(red: 0.27, green: 0.43, blue: 0.38)
        }
    }

    static var inkTertiary: Color {
        switch ChuckTheme.current {
        case .appMuncher: Color(red: 0.48, green: 0.56, blue: 0.70)
        case .classicStudio: Color(red: 0.56, green: 0.59, blue: 0.65)
        case .midnightAlley: Color(red: 0.50, green: 0.54, blue: 0.62)
        case .warmPaper: Color(red: 0.58, green: 0.53, blue: 0.48)
        case .mintClean: Color(red: 0.44, green: 0.58, blue: 0.53)
        }
    }

    static var brandRed: Color {
        switch ChuckTheme.current {
        case .appMuncher: Color(red: 1.0, green: 0.31, blue: 0.31)
        case .classicStudio, .mintClean: Color(red: 0.89, green: 0.21, blue: 0.20)
        case .midnightAlley: Color(red: 0.98, green: 0.32, blue: 0.30)
        case .warmPaper: Color(red: 0.84, green: 0.24, blue: 0.18)
        }
    }

    static var brandRedSoft: Color { brandRed.opacity(ChuckTheme.current.isDark ? 0.20 : 0.09) }

    static var mascotBlue: Color {
        switch ChuckTheme.current {
        case .appMuncher: Color(red: 0.22, green: 0.64, blue: 1.0)
        case .classicStudio, .warmPaper: Color(red: 0.08, green: 0.45, blue: 0.95)
        case .midnightAlley: Color(red: 0.32, green: 0.64, blue: 1.0)
        case .mintClean: Color(red: 0.06, green: 0.54, blue: 0.44)
        }
    }

    static var mascotBlueSoft: Color { mascotBlue.opacity(ChuckTheme.current.isDark ? 0.20 : 0.09) }

    static var successGreen: Color {
        switch ChuckTheme.current {
        case .appMuncher: Color(red: 0.18, green: 0.88, blue: 0.50)
        case .midnightAlley: Color(red: 0.24, green: 0.80, blue: 0.50)
        case .classicStudio, .warmPaper, .mintClean: Color(red: 0.10, green: 0.60, blue: 0.34)
        }
    }

    static var successGreenSoft: Color { successGreen.opacity(ChuckTheme.current.isDark ? 0.20 : 0.10) }

    static var warningAmber: Color {
        switch ChuckTheme.current {
        case .appMuncher: Color(red: 1.0, green: 0.72, blue: 0.24)
        case .midnightAlley: Color(red: 0.98, green: 0.68, blue: 0.22)
        case .classicStudio, .warmPaper, .mintClean: Color(red: 0.84, green: 0.46, blue: 0.04)
        }
    }

    static var warningAmberSoft: Color { warningAmber.opacity(ChuckTheme.current.isDark ? 0.20 : 0.10) }
}

struct ChuckItWordmark: View {
    let size: CGFloat
    let weight: Font.Weight

    var body: some View {
        // RFO2 — Two-run App Muncher wordmark with explicit foreground styles and fixedSize so macOS toolbars never clip or tint-wash "App".
        HStack(spacing: 0) {
            Text("App ")
                .foregroundStyle(ChuckItPalette.inkPrimary)
            Text("Muncher")
                .foregroundStyle(ChuckItPalette.brandRed)
        }
        .font(.system(size: size, weight: weight, design: .rounded))
        .tracking(-0.3)
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("App Muncher")
    }
}
