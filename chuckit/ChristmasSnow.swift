// RFO2 — ChristmasSnow.swift
// RFO2 — Antigravity-style ambient multi-depth snowfall overlay shown exclusively
// RFO2 — during the week of Christmas (December 20–26). Renders analytically on a single
// RFO2 — GPU-accelerated Canvas with zero CPU/GPU cost outside Christmas week and honors Reduce Motion.

import SwiftUI

/// RFO2 — Calendar gate restricting winter snowfall strictly to the week of Christmas (Dec 20–26).
enum ChristmasSeason {
    /// RFO2 — Optional defaults key allowing manual preview outside Dec 20–26 without adding menu clutter.
    static let previewDefaultsKey = "appMuncherPreviewChristmasSnow"

    /// RFO2 — True only between December 20 and December 26 (inclusive) in the user's local calendar.
    static func isChristmasWeek(date: Date = Date(), calendar: Calendar = .current) -> Bool {
        if UserDefaults.standard.bool(forKey: previewDefaultsKey) { return true }
        let parts = calendar.dateComponents([.month, .day], from: date)
        guard let month = parts.month, let day = parts.day else { return false }
        return month == 12 && (20...26).contains(day)
    }
}

/// RFO2 — Serene, non-interactive parallax snowfall layer inspired by Antigravity's winter canvas.
struct ChristmasSnowOverlay: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startedAt = Date()

    // RFO2 — Precomputed deterministic snowflake descriptors across 3 parallax depth planes.
    private struct Flake {
        let seedX: Double
        let seedY: Double
        let radius: CGFloat
        let speed: Double
        let swayAmp: Double
        let swayFreq: Double
        let phase: Double
        let opacity: Double
        let crystalline: Bool
        let spinSpeed: Double
    }

    private static let flakes: [Flake] = {
        var result: [Flake] = []
        // RFO2 — Deterministic LCG so flake layout stays balanced and flicker-free across frames.
        var state: UInt64 = 0xC0FFEE_1225_2026
        func nextUnit() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double((state >> 33) & 0x7FFF_FFFF) / Double(0x7FFF_FFFF)
        }

        // RFO2 — Layer 0: Far pinpoint flakes (22 particles)
        for _ in 0..<22 {
            result.append(Flake(
                seedX: nextUnit(),
                seedY: nextUnit(),
                radius: CGFloat(1.1 + nextUnit() * 0.8),
                speed: 17.0 + nextUnit() * 10.0,
                swayAmp: 6.0 + nextUnit() * 8.0,
                swayFreq: 0.35 + nextUnit() * 0.35,
                phase: nextUnit() * .pi * 2.0,
                opacity: 0.30 + nextUnit() * 0.18,
                crystalline: false,
                spinSpeed: 0
            ))
        }

        // RFO2 — Layer 1: Mid drifting flakes (24 particles)
        for i in 0..<24 {
            result.append(Flake(
                seedX: nextUnit(),
                seedY: nextUnit(),
                radius: CGFloat(2.0 + nextUnit() * 1.3),
                speed: 27.0 + nextUnit() * 15.0,
                swayAmp: 12.0 + nextUnit() * 14.0,
                swayFreq: 0.42 + nextUnit() * 0.38,
                phase: nextUnit() * .pi * 2.0,
                opacity: 0.48 + nextUnit() * 0.24,
                crystalline: i % 5 == 0,
                spinSpeed: (nextUnit() - 0.5) * 0.9
            ))
        }

        // RFO2 — Layer 2: Near soft bokeh & crystalline flakes (12 particles)
        for i in 0..<12 {
            result.append(Flake(
                seedX: nextUnit(),
                seedY: nextUnit(),
                radius: CGFloat(3.3 + nextUnit() * 1.6),
                speed: 40.0 + nextUnit() * 18.0,
                swayAmp: 18.0 + nextUnit() * 16.0,
                swayFreq: 0.38 + nextUnit() * 0.34,
                phase: nextUnit() * .pi * 2.0,
                opacity: 0.58 + nextUnit() * 0.26,
                crystalline: i % 2 == 0,
                spinSpeed: (nextUnit() - 0.5) * 1.1
            ))
        }
        return result
    }()

    var body: some View {
        // RFO2 — Zero TimelineView or Canvas work outside December 20–26.
        if ChristmasSeason.isChristmasWeek() {
            TimelineView(.animation(paused: reduceMotion)) { context in
                let elapsed = reduceMotion ? 0.0 : max(0, context.date.timeIntervalSince(startedAt))
                let isDark = ChuckTheme.current.isDark

                Canvas { gc, size in
                    guard size.width > 0, size.height > 0 else { return }
                    let wrapH = Double(size.height) + 28.0
                    let wrapW = Double(size.width) + 24.0

                    // RFO2 — Gentle ambient breeze oscillating slowly across the whole scene.
                    let breezeDrift = elapsed * 6.5

                    for flake in Self.flakes {
                        let rawY = (flake.seedY * wrapH + elapsed * flake.speed).truncatingRemainder(dividingBy: wrapH)
                        let y = CGFloat(rawY - 14.0)

                        let sway = sin(elapsed * flake.swayFreq + flake.phase) * flake.swayAmp
                        var rawX = (flake.seedX * wrapW + breezeDrift * (Double(flake.radius) / 3.0) + sway)
                            .truncatingRemainder(dividingBy: wrapW)
                        if rawX < 0 { rawX += wrapW }
                        let x = CGFloat(rawX - 12.0)

                        // RFO2 — Soft fade near top and bottom window margins for seamless entry/exit.
                        let topFade = min(1.0, max(0.0, Double(y + 10.0) / 34.0))
                        let botFade = min(1.0, max(0.0, Double(size.height - y + 6.0) / 48.0))
                        let alpha = flake.opacity * topFade * botFade
                        if alpha < 0.02 { continue }

                        let pt = CGPoint(x: x, y: y)

                        if flake.crystalline {
                            drawCrystalFlake(
                                in: &gc,
                                at: pt,
                                radius: flake.radius * 1.45,
                                angle: elapsed * flake.spinSpeed + flake.phase,
                                alpha: alpha,
                                isDark: isDark
                            )
                        } else {
                            drawSoftFlake(in: &gc, at: pt, radius: flake.radius, alpha: alpha, isDark: isDark)
                        }
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    // RFO2 — Soft frosted snow orb: luminous icy-white on dark themes, frosted white with cool-blue rim on light themes.
    private func drawSoftFlake(in gc: inout GraphicsContext, at pt: CGPoint, radius: CGFloat, alpha: Double, isDark: Bool) {
        let haloR = radius * (isDark ? 1.85 : 1.55)
        let haloRect = CGRect(x: pt.x - haloR, y: pt.y - haloR, width: haloR * 2, height: haloR * 2)
        let haloColor = isDark
            ? Color(red: 0.78, green: 0.90, blue: 1.0).opacity(alpha * 0.28)
            : Color(red: 0.36, green: 0.58, blue: 0.86).opacity(alpha * 0.36)
        gc.fill(Path(ellipseIn: haloRect), with: .color(haloColor))

        let coreRect = CGRect(x: pt.x - radius, y: pt.y - radius, width: radius * 2, height: radius * 2)
        let coreColor = isDark
            ? Color(red: 0.96, green: 0.985, blue: 1.0).opacity(alpha)
            : Color(red: 0.97, green: 0.99, blue: 1.0).opacity(min(1.0, alpha * 1.15))
        gc.fill(Path(ellipseIn: coreRect), with: .color(coreColor))

        if !isDark {
            gc.stroke(
                Path(ellipseIn: coreRect),
                with: .color(Color(red: 0.45, green: 0.67, blue: 0.92).opacity(alpha * 0.55)),
                lineWidth: 0.75
            )
        }
    }

    // RFO2 — Delicate 6-point rotating crystalline snowflake matching Antigravity's winter sparkle.
    private func drawCrystalFlake(in gc: inout GraphicsContext, at pt: CGPoint, radius: CGFloat, angle: Double, alpha: Double, isDark: Bool) {
        let strokeColor = isDark
            ? Color(red: 0.92, green: 0.97, blue: 1.0).opacity(alpha * 0.92)
            : Color(red: 0.38, green: 0.62, blue: 0.90).opacity(alpha * 0.72)

        var arms = Path()
        for i in 0..<3 {
            let a = angle + Double(i) * (.pi / 3.0)
            let dx = CGFloat(cos(a)) * radius
            let dy = CGFloat(sin(a)) * radius
            arms.move(to: CGPoint(x: pt.x - dx, y: pt.y - dy))
            arms.addLine(to: CGPoint(x: pt.x + dx, y: pt.y + dy))
        }

        gc.stroke(arms, with: .color(strokeColor), style: StrokeStyle(lineWidth: 1.15, lineCap: .round))

        let centerR = radius * 0.28
        let centerRect = CGRect(x: pt.x - centerR, y: pt.y - centerR, width: centerR * 2, height: centerR * 2)
        gc.fill(
            Path(ellipseIn: centerRect),
            with: .color(Color.white.opacity(isDark ? alpha : min(1.0, alpha * 1.1)))
        )
    }
}
