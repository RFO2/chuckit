// RFO2 — ChuckGlass.swift
// RFO2 — Shared surface treatment: crisp elevated white cards, pill controls, badges,
// RFO2 — spacing scale, row hover and Quick Look preview helper.

import AppKit
import Quartz
import SwiftUI

/// RFO2 — One 4pt spacing scale for every screen.
enum ChuckSpace {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let s: CGFloat = 12
    static let m: CGFloat = 16
    static let l: CGFloat = 24
    static let xl: CGFloat = 32
    static let radius: CGFloat = 16
    static let smallRadius: CGFloat = 10
}

private struct GlassCard: ViewModifier {
    var padding: CGFloat
    var cornerRadius: CGFloat
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .padding(padding)
            // RFO2 — Adaptive elevated studio card: crisp hairline stroke and dual-layer ambient elevation
            // RFO2 — tuned for both dark App Muncher / Midnight Alley finishes and light studio themes.
            .background(ChuckItPalette.dropArea, in: shape)
            .overlay { shape.strokeBorder(ChuckItPalette.hairline, lineWidth: 1) }
            .shadow(color: Color.black.opacity(ChuckTheme.current.isDark ? 0.30 : 0.045), radius: ChuckTheme.current.isDark ? 18 : 14, y: ChuckTheme.current.isDark ? 6 : 4)
            .shadow(color: Color.black.opacity(ChuckTheme.current.isDark ? 0.16 : 0.03), radius: 2, y: 1)
    }
}

private struct HoverHighlight: ViewModifier {
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(ChuckItPalette.mascotBlue.opacity(hovering ? 0.045 : 0))
                    .padding(.horizontal, -6)
            }
            .onHover { inside in
                withAnimation(reduceMotion ? nil : .spring(duration: 0.18, bounce: 0)) { hovering = inside }
            }
    }
}

extension View {
    /// RFO2 — Elevated white card with hairline edge and soft dual-layer ambient shadow.
    func glassCard(padding: CGFloat = ChuckSpace.m, cornerRadius: CGFloat = ChuckSpace.radius) -> some View {
        modifier(GlassCard(padding: padding, cornerRadius: cornerRadius))
    }
    /// RFO2 — Subtle native-list hover wash.
    func hoverHighlight() -> some View { modifier(HoverHighlight()) }
}

/// RFO2 — Crisp Apple/Google tactile pill button style.
enum ChuckButtonVariant {
    case primaryRed
    case primaryBlue
    case secondaryWhite
    case subtle
}

struct ChuckPillButtonStyle: ButtonStyle {
    var variant: ChuckButtonVariant = .secondaryWhite
    var compact: Bool = false
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(compact ? .subheadline.weight(.medium) : .subheadline.weight(.semibold))
            .foregroundColor(foregroundColor)
            .padding(.horizontal, compact ? 14 : 20)
            .padding(.vertical, compact ? 7 : 10)
            .background(backgroundColor(pressed: pressed), in: Capsule())
            .overlay {
                if variant == .secondaryWhite {
                    Capsule().strokeBorder(hovering ? ChuckItPalette.hairlineStrong : ChuckItPalette.hairline, lineWidth: 1)
                }
            }
            .shadow(
                color: shadowColor,
                radius: pressed ? 2 : (hovering ? 8 : 5),
                y: pressed ? 1 : (hovering ? 3 : 2)
            )
            .scaleEffect(pressed ? 0.975 : 1.0)
            .opacity(isEnabled ? 1 : 0.45)
            .contentShape(Capsule())
            .animation(.spring(duration: 0.18, bounce: 0.15), value: pressed)
            .animation(.easeOut(duration: 0.15), value: hovering)
            .onHover { hovering = $0 }
    }

    private var foregroundColor: Color {
        switch variant {
        case .primaryRed, .primaryBlue: .white
        case .secondaryWhite: ChuckItPalette.inkPrimary
        case .subtle: ChuckItPalette.inkSecondary
        }
    }

    private func backgroundColor(pressed: Bool) -> Color {
        switch variant {
        case .primaryRed:
            return pressed ? ChuckItPalette.brandRed.opacity(0.86) : (hovering ? ChuckItPalette.brandRed.opacity(0.93) : ChuckItPalette.brandRed)
        case .primaryBlue:
            return pressed ? ChuckItPalette.mascotBlue.opacity(0.86) : (hovering ? ChuckItPalette.mascotBlue.opacity(0.93) : ChuckItPalette.mascotBlue)
        case .secondaryWhite:
            // RFO2 — Adaptive elevated button fill so dark themes stay sleek instead of glaring white.
            return pressed ? ChuckItPalette.surfaceMuted : (hovering ? ChuckItPalette.controlHover : ChuckItPalette.controlSurface)
        case .subtle:
            return pressed ? ChuckItPalette.surfaceMuted : (hovering ? ChuckItPalette.surfaceMuted.opacity(0.85) : ChuckItPalette.surfaceMuted.opacity(0.55))
        }
    }

    private var shadowColor: Color {
        switch variant {
        case .primaryRed: ChuckItPalette.brandRed.opacity(0.24)
        case .primaryBlue: ChuckItPalette.mascotBlue.opacity(0.22)
        case .secondaryWhite: Color.black.opacity(ChuckTheme.current.isDark ? 0.22 : 0.05)
        case .subtle: .clear
        }
    }
}

/// RFO2 — Compact status or category chip used across Review, Drop and Done screens.
struct ChuckBadge: View {
    let text: String
    var icon: String? = nil
    var tint: Color = ChuckItPalette.inkSecondary
    var background: Color = ChuckItPalette.surfaceMuted

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
            }
            Text(text)
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
        }
        .foregroundColor(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(background, in: Capsule())
    }
}

/// RFO2 — Live Full Disk Access indicator pill for the toolbar and onboarding.
struct FullDiskAccessPill: View {
    let isGranted: Bool
    var action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Circle()
                    .fill(isGranted ? ChuckItPalette.successGreen : ChuckItPalette.warningAmber)
                    .frame(width: 7, height: 7)
                Text(isGranted ? "Full Disk Access" : "Enable Full Disk Access")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(isGranted ? ChuckItPalette.successGreen : ChuckItPalette.warningAmber)
                if !isGranted {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(ChuckItPalette.warningAmber.opacity(0.8))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                (isGranted ? ChuckItPalette.successGreenSoft : ChuckItPalette.warningAmberSoft)
                    .opacity(hovering ? 1.35 : 1.0),
                in: Capsule()
            )
            .overlay {
                Capsule()
                    .strokeBorder((isGranted ? ChuckItPalette.successGreen : ChuckItPalette.warningAmber).opacity(0.18), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(isGranted ? "Full Disk Access is active — AppMuncher can inspect protected app containers." : "Grant Full Disk Access so AppMuncher can inspect protected app containers without prompts.")
    }
}

/// RFO2 — Hero freed-space figure that rolls up to its value.
struct RollingBytes: View, Animatable {
    var bytes: Double
    var animatableData: Double {
        get { bytes }
        set { bytes = newValue }
    }
    var body: some View {
        Text(ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file))
            .font(.system(size: 46, weight: .bold, design: .rounded).monospacedDigit())
            .foregroundColor(ChuckItPalette.inkPrimary)
            .contentTransition(.numericText())
    }
}

/// RFO2 — File icon loaded once per row, so scrolling never re-asks Launch Services.
struct CachedFileIcon: View {
    let url: URL
    var size: CGFloat = 26
    @State private var image: NSImage?
    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().interpolation(.high)
            } else {
                Color.clear
            }
        }
        .frame(width: size, height: size)
        .task(id: url) { image = NSWorkspace.shared.icon(forFile: url.path) }
    }
}

/// RFO2 — Native macOS Quick Look panel controller so users can inspect any candidate before chucking.
@MainActor
final class QuickLookController: NSObject, QLPreviewPanelDataSource, QLPreviewPanelDelegate {
    static let shared = QuickLookController()
    private var previewURL: URL?

    func preview(_ url: URL) {
        previewURL = url
        guard let panel = QLPreviewPanel.shared() else { return }
        panel.dataSource = self
        panel.delegate = self
        if panel.isVisible {
            panel.reloadData()
        } else {
            panel.makeKeyAndOrderFront(nil)
            panel.reloadData()
        }
    }

    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        previewURL == nil ? 0 : 1
    }

    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> (any QLPreviewItem)! {
        previewURL as NSURL?
    }
}
