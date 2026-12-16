// RFO2 — SearchingCan.swift
// RFO2 — True 120Hz ProMotion omnidirectional gobbling arena, arcade video-game health bar,
// RFO2 — and celebratory victory overlays shared by scanning and deletion screens.
// RFO2 — All per-frame trajectories, velocity lean, 3D yaw, squash-and-stretch, hinged lid chomp,
// RFO2 — particle crumbs, and liquid HUD shimmer evaluate analytically from elapsed display time
// RFO2 — inside uncapped TimelineView(.animation) so ProMotion displays stay locked at 120fps.
// RFO2 — See DEVELOPMENT.md for the full workflow and file map.

import AppKit
import SwiftUI

/// RFO2 — Visual mood for the 120Hz gobbling arena and arcade status gauge.
enum ChuckActivityMode {
    case scanning
    case trashing

    var beatDuration: TimeInterval {
        switch self {
        case .scanning: return 0.78
        case .trashing: return 0.56
        }
    }

    var primaryAccent: Color {
        switch self {
        case .scanning: return ChuckItPalette.mascotBlue
        case .trashing: return ChuckItPalette.brandRed
        }
    }

    var secondaryAccent: Color {
        switch self {
        case .scanning: return Color(red: 0.14, green: 0.80, blue: 0.98)
        case .trashing: return Color(red: 0.99, green: 0.62, blue: 0.14)
        }
    }

    var hudLabel: String {
        switch self {
        case .scanning: return "SCAN POWER"
        case .trashing: return "CHUCK POWER"
        }
    }
}

/// RFO2 — Shared 120Hz ProMotion omnidirectional gobbling stage for scanning and Trash screens.
/// RFO2 — Honors Reduce Motion with a calm centered ChuckCanFigure pose.
struct ChuckItSearchingCan: View {
    var mode: ChuckActivityMode = .scanning
    // RFO2 — Optional target app icon so mini app-icon shards spiral straight into Chuck's chute.
    var targetIcon: NSImage? = nil
    var isVictory: Bool = false
    var victoryHeadline: String? = nil
    var victorySubline: String? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startedAt = Date()
    @State private var victoryStartedAt: Date? = nil

    private let stageWidth: CGFloat = 380
    private let stageHeight: CGFloat = 216
    private let baseCanWidth: CGFloat = 86

    // RFO2 — 8-sector omnidirectional arena waypoints covering every compass direction
    // RFO2 — (NE, W, SE, N, SW, E, NW, S) so Chuck sweeps and gobbles in every direction.
    private static let waypoints: [CGPoint] = [
        CGPoint(x: 0.82, y: -0.74),  // NE
        CGPoint(x: -0.88, y: 0.10),  // W
        CGPoint(x: 0.74, y: 0.78),   // SE
        CGPoint(x: 0.06, y: -0.86),  // N
        CGPoint(x: -0.80, y: 0.74),  // SW
        CGPoint(x: 0.88, y: -0.06),  // E
        CGPoint(x: -0.76, y: -0.76), // NW
        CGPoint(x: -0.04, y: 0.82)   // S
    ]

    var body: some View {
        Group {
            if reduceMotion {
                reducedMotionStage
            } else {
                TimelineView(.animation) { context in
                    let elapsed = max(0, context.date.timeIntervalSince(startedAt))
                    let victoryAge = victoryStartedAt.map { max(0, context.date.timeIntervalSince($0)) }
                    let pose = evaluatePose(elapsed: elapsed, victoryAge: victoryAge)

                    ZStack {
                        // RFO2 — Single GPU-accelerated Canvas for sonar ripples, swoosh trails,
                        // RFO2 — 360° leftover packets, chomp sparks, contact shadow, and victory confetti.
                        Canvas { gc, size in
                            drawArena(
                                in: &gc,
                                size: size,
                                elapsed: elapsed,
                                pose: pose,
                                victoryAge: victoryAge
                            )
                        }

                        // RFO2 — Articulated 3D ChuckCan driven smoothly at native 120Hz ProMotion refresh,
                        // RFO2 — hinging his lid open toward whichever direction he is gobbling.
                        ChuckCanFigure(
                            width: baseCanWidth,
                            lidOpen: pose.lidOpen,
                            tilt: pose.tilt,
                            squashX: pose.squashX * pose.depthScale,
                            squashY: pose.squashY * pose.depthScale,
                            yaw: pose.yaw,
                            lidOpensRight: pose.facingRight,
                            suctionGlow: isVictory ? ChuckItPalette.successGreen : mode.secondaryAccent
                        )
                        .shadow(
                            color: (isVictory ? ChuckItPalette.successGreen : mode.primaryAccent)
                                .opacity(isVictory ? 0.34 : 0.16),
                            radius: isVictory ? 18 : 10,
                            y: 4
                        )
                        .offset(x: pose.position.x, y: pose.position.y + pose.hopOffset)

                        if isVictory, let headline = victoryHeadline {
                            ChuckVictoryBanner(
                                headline: headline,
                                subline: victorySubline,
                                age: victoryAge ?? 0
                            )
                        }
                    }
                    .frame(width: stageWidth, height: stageHeight)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
            }
        }
        .onChange(of: isVictory) { _, won in
            if won && victoryStartedAt == nil {
                victoryStartedAt = Date()
            } else if !won {
                victoryStartedAt = nil
            }
        }
        .accessibilityHidden(true)
    }

    private var reducedMotionStage: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    (isVictory ? ChuckItPalette.successGreen : mode.primaryAccent)
                        .opacity(0.08)
                )
            ChuckCanFigure(width: 96, lidOpen: isVictory ? 0.32 : 0.18, tilt: 0)
            if isVictory, let headline = victoryHeadline {
                ChuckVictoryBanner(headline: headline, subline: victorySubline, age: 1.0)
            }
        }
        .frame(width: stageWidth, height: stageHeight)
    }

    // MARK: - 120Hz Analytic Motion Physics

    private struct MascotPose {
        var position: CGPoint
        var hopOffset: CGFloat
        var lidOpen: Double
        var tilt: Double
        var yaw: Double
        var squashX: CGFloat
        var squashY: CGFloat
        var depthScale: CGFloat
        var facingRight: Bool
        var beatIndex: Int
        var beatPhase: Double
        var fromPoint: CGPoint
        var toPoint: CGPoint
        var controlPoint: CGPoint
    }

    private func stagePoint(for normalized: CGPoint) -> CGPoint {
        CGPoint(x: normalized.x * 118, y: normalized.y * 44)
    }

    private func waypoint(at index: Int) -> CGPoint {
        let list = Self.waypoints
        let wrapped = ((index % list.count) + list.count) % list.count
        return stagePoint(for: list[wrapped])
    }

    private func bezierControl(from a: CGPoint, to b: CGPoint, index: Int) -> CGPoint {
        let mid = CGPoint(x: (a.x + b.x) * 0.5, y: (a.y + b.y) * 0.5)
        let dx = b.x - a.x
        let dy = b.y - a.y
        let sign: CGFloat = (index % 2 == 0) ? 1 : -1
        return CGPoint(
            x: mid.x - dy * 0.22 * sign,
            y: mid.y + dx * 0.14 * sign - 10
        )
    }

    private func quadBezier(from a: CGPoint, control c: CGPoint, to b: CGPoint, t: CGFloat) -> CGPoint {
        let inv = 1 - t
        return CGPoint(
            x: inv * inv * a.x + 2 * inv * t * c.x + t * t * b.x,
            y: inv * inv * a.y + 2 * inv * t * c.y + t * t * b.y
        )
    }

    private func quadBezierTangent(from a: CGPoint, control c: CGPoint, to b: CGPoint, t: CGFloat) -> CGPoint {
        let inv = 1 - t
        return CGPoint(
            x: 2 * inv * (c.x - a.x) + 2 * t * (b.x - c.x),
            y: 2 * inv * (c.y - a.y) + 2 * t * (b.y - c.y)
        )
    }

    // RFO2 — Smooth C² quintic dash easing with slight athletic glide-in.
    private func easeDash(_ x: Double) -> Double {
        let t = max(0, min(1, x))
        return t * t * t * (t * (t * 6 - 15) + 10)
    }

    private func evaluatePose(elapsed: TimeInterval, victoryAge: TimeInterval?) -> MascotPose {
        let duration = mode.beatDuration
        let rawBeat = elapsed / duration
        let beatIndex = Int(floor(rawBeat))
        let u = rawBeat - floor(rawBeat)

        let from = waypoint(at: beatIndex)
        let to = waypoint(at: beatIndex + 1)
        let ctrl = bezierControl(from: from, to: to, index: beatIndex)

        // RFO2 — Victory beat: smoothly glide dead-center and perform a celebratory spring hop.
        if let vAge = victoryAge {
            let settleT = min(1.0, vAge / 0.24)
            let easedSettle = easeDash(settleT)
            let basePos = quadBezier(from: from, control: ctrl, to: to, t: CGFloat(easeDash(min(1, u / 0.62))))
            let centerPos = CGPoint(
                x: basePos.x * CGFloat(1 - easedSettle),
                y: basePos.y * CGFloat(1 - easedSettle) + 8 * CGFloat(easedSettle)
            )
            let hopCycle = min(1.0, max(0.0, (vAge - 0.12) / 0.55))
            let hop = -26.0 * sin(hopCycle * .pi) * exp(-1.2 * hopCycle)
            let bounce = exp(-6.0 * vAge) * sin(20.0 * vAge)
            return MascotPose(
                position: centerPos,
                hopOffset: CGFloat(hop),
                lidOpen: min(1.0, 0.35 + 0.55 * sin(min(1, vAge / 0.45) * .pi)),
                tilt: Double(bounce * 10),
                yaw: Double(sin(vAge * 10) * 14 * exp(-2.4 * vAge)),
                squashX: CGFloat(1.0 - 0.10 * bounce),
                squashY: CGFloat(1.0 + 0.12 * bounce),
                depthScale: 1.08,
                facingRight: false,
                beatIndex: beatIndex,
                beatPhase: u,
                fromPoint: from,
                toPoint: to,
                controlPoint: ctrl
            )
        }

        // RFO2 — Dash runs 0.00 -> 0.62; chomp slam + recoil runs 0.62 -> 1.00.
        let dashFraction = min(1.0, u / 0.62)
        let easedDash = easeDash(dashFraction)
        let pos = quadBezier(from: from, control: ctrl, to: to, t: CGFloat(easedDash))
        let tangent = quadBezierTangent(from: from, control: ctrl, to: to, t: CGFloat(easedDash))

        // Speed envelope peaks mid-dash and smoothly settles to zero at arrival.
        let speedEnvelope = u < 0.62 ? sin(dashFraction * .pi) : 0
        let vx = Double(tangent.x) * speedEnvelope
        let tilt = max(-18, min(18, vx * 0.065))
        let yaw = max(-24, min(24, vx * 0.09))
        let hopOffset = CGFloat(-11.0 * speedEnvelope)

        // Lid opens wide on approach, slams shut at u = 0.64, then gives a tactile double-bounce.
        let lidOpen: Double
        if u < 0.18 {
            lidOpen = 0.08
        } else if u < 0.62 {
            let openT = (u - 0.18) / 0.44
            lidOpen = 0.08 + 0.92 * easeDash(openT)
        } else if u < 0.72 {
            let slamT = (u - 0.62) / 0.10
            lidOpen = max(0, 1.0 - slamT * slamT)
        } else if u < 0.90 {
            let reboundT = (u - 0.72) / 0.18
            lidOpen = 0.22 * sin(reboundT * .pi)
        } else {
            lidOpen = 0.06
        }

        // Squash-and-stretch impulse right on chomp impact (u >= 0.66).
        var squashX: CGFloat = 1.0 + CGFloat(0.05 * speedEnvelope)
        var squashY: CGFloat = 1.0 - CGFloat(0.03 * speedEnvelope)
        if u >= 0.65 {
            let s = (u - 0.65) / 0.35
            let damp = exp(-6.5 * s) * sin(14.5 * s)
            squashX = CGFloat(1.0 + 0.16 * damp)
            squashY = CGFloat(1.0 - 0.14 * damp)
        }

        // Subtle 2.5D depth scaling as Chuck swoops toward the front or back of the arena.
        let yNorm = max(-1, min(1, Double(pos.y) / 48.0))
        let depthScale = CGFloat(0.90 + 0.16 * ((yNorm + 1.0) * 0.5))
        // RFO2 — Open the hinged lid toward the horizontal direction Chuck is lunging.
        let facingRight = (to.x - from.x) > 0

        return MascotPose(
            position: pos,
            hopOffset: hopOffset,
            lidOpen: lidOpen,
            tilt: tilt,
            yaw: yaw,
            squashX: squashX,
            squashY: squashY,
            depthScale: depthScale,
            facingRight: facingRight,
            beatIndex: beatIndex,
            beatPhase: u,
            fromPoint: from,
            toPoint: to,
            controlPoint: ctrl
        )
    }

    // MARK: - GPU 120Hz Canvas Rendering

    private func drawArena(
        in gc: inout GraphicsContext,
        size: CGSize,
        elapsed: TimeInterval,
        pose: MascotPose,
        victoryAge: TimeInterval?
    ) {
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.54)
        let accent = isVictory ? ChuckItPalette.successGreen : mode.primaryAccent
        let accent2 = isVictory ? Color(red: 0.30, green: 0.95, blue: 0.58) : mode.secondaryAccent

        // 1. Subtle glowing arena backdrop & concentric 120Hz sonar rings
        let bgRect = CGRect(origin: .zero, size: size)
        gc.fill(
            Path(roundedRect: bgRect, cornerRadius: 20),
            with: .radialGradient(
                Gradient(colors: [
                    accent.opacity(isVictory ? 0.22 : 0.11),
                    accent.opacity(0.03),
                    Color.clear
                ]),
                center: center,
                startRadius: 8,
                endRadius: size.width * 0.56
            )
        )

        for ringIndex in 0..<3 {
            let phase = (elapsed * (mode == .trashing ? 0.95 : 0.65) + Double(ringIndex) / 3.0)
                .truncatingRemainder(dividingBy: 1.0)
            let rx = 28 + phase * 155
            let ry = 16 + phase * 76
            let ringRect = CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2)
            gc.stroke(
                Path(ellipseIn: ringRect),
                with: .color(accent.opacity((1.0 - phase) * (isVictory ? 0.32 : 0.18))),
                lineWidth: 1.25
            )
        }

        // 2. Live grounded contact shadow tracking Chuck's exact 120Hz (x, y) & hop height
        let chuckCenter = CGPoint(x: center.x + pose.position.x, y: center.y + pose.position.y)
        let shadowLift = max(0, -pose.hopOffset)
        let shadowScale = max(0.68, 1.0 - shadowLift / 90.0) * pose.depthScale
        let shadowW = 68 * shadowScale
        let shadowH = 14 * shadowScale
        let shadowRect = CGRect(
            x: chuckCenter.x - shadowW * 0.5,
            y: chuckCenter.y + 42 * pose.depthScale - shadowH * 0.5,
            width: shadowW,
            height: shadowH
        )
        gc.fill(
            Path(ellipseIn: shadowRect),
            with: .color(Color.black.opacity(0.14 * Double(shadowScale)))
        )

        // 3. Silky 120Hz velocity motion-trail ribbon behind Chuck while roving
        if victoryAge == nil && pose.beatPhase < 0.72 {
            let steps = 10
            let dashNow = min(1.0, pose.beatPhase / 0.62)
            for i in 1...steps {
                let sampleU = max(0, dashNow - Double(i) * 0.035)
                let eased = easeDash(sampleU)
                let pt = quadBezier(from: pose.fromPoint, control: pose.controlPoint, to: pose.toPoint, t: CGFloat(eased))
                let canvasPt = CGPoint(x: center.x + pt.x, y: center.y + pt.y)
                let frac = 1.0 - Double(i) / Double(steps + 1)
                let r = CGFloat(22 * frac)
                let orbRect = CGRect(x: canvasPt.x - r, y: canvasPt.y - r * 0.7, width: r * 2, height: r * 1.4)
                gc.fill(
                    Path(ellipseIn: orbRect),
                    with: .color(accent2.opacity(0.16 * frac * frac))
                )
            }
        }

        // 4. Omnidirectional leftover file/folder/cache packets being gobbled from all 360°
        if victoryAge == nil {
            let mouthPoint = CGPoint(
                x: chuckCenter.x,
                y: chuckCenter.y + pose.hopOffset - 22 * pose.depthScale
            )

            // Current target cluster being vacuumed right into Chuck's open chute
            drawPacketCluster(
                in: &gc,
                targetPoint: CGPoint(x: center.x + pose.toPoint.x, y: center.y + pose.toPoint.y),
                mouthPoint: mouthPoint,
                beatIndex: pose.beatIndex,
                u: pose.beatPhase,
                elapsed: elapsed,
                accent: accent,
                accent2: accent2
            )

            // Next waypoint cluster peeking in early so the arena always has items across multiple directions
            if pose.beatPhase > 0.30 {
                let nextPt = waypoint(at: pose.beatIndex + 2)
                let fadeIn = min(1.0, (pose.beatPhase - 0.30) / 0.45)
                drawAmbientCluster(
                    in: &gc,
                    anchor: CGPoint(x: center.x + nextPt.x, y: center.y + nextPt.y),
                    seed: pose.beatIndex + 2,
                    elapsed: elapsed,
                    alpha: fadeIn * 0.85,
                    accent: accent,
                    accent2: accent2
                )
            }

            // Secondary opposite-corner teaser crumbs for lively 360° depth
            let farPt = waypoint(at: pose.beatIndex + 4)
            drawAmbientCluster(
                in: &gc,
                anchor: CGPoint(x: center.x + farPt.x, y: center.y + farPt.y),
                seed: pose.beatIndex + 4,
                elapsed: elapsed,
                alpha: 0.42,
                accent: accent2,
                accent2: accent
            )

            // 5. Chomp burst sparks, rim puffs, and floating arcade popups right on snap (u: 0.63 -> 0.98)
            if pose.beatPhase >= 0.63 {
                let burstT = min(1.0, (pose.beatPhase - 0.63) / 0.35)
                drawChompBurst(
                    in: &gc,
                    origin: mouthPoint,
                    seed: pose.beatIndex,
                    t: burstT,
                    accent: accent,
                    accent2: accent2
                )
                drawArcadeChompPopup(
                    in: &gc,
                    origin: mouthPoint,
                    seed: pose.beatIndex,
                    t: burstT,
                    accent: accent,
                    accent2: accent2
                )
            }
        }

        // 6. Victory shockwave + celebratory emerald & gold confetti fountain!
        if let vAge = victoryAge {
            drawVictoryConfetti(in: &gc, center: center, vAge: vAge)
        }
    }

    private func drawPacketCluster(
        in gc: inout GraphicsContext,
        targetPoint: CGPoint,
        mouthPoint: CGPoint,
        beatIndex: Int,
        u: Double,
        elapsed: TimeInterval,
        accent: Color,
        accent2: Color
    ) {
        // 5 distinct leftover packets orbiting the target zone before getting vacuumed in.
        for i in 0..<5 {
            let angle = Double(i) * (2.0 * .pi / 5.0) + Double(beatIndex) * 0.9
            let radius = 18.0 + Double((i + beatIndex) % 3) * 11.0
            let bob = sin(elapsed * 7.0 + Double(i) * 1.4) * 3.5
            let homePt = CGPoint(
                x: targetPoint.x + CGFloat(cos(angle) * radius),
                y: targetPoint.y + CGFloat(sin(angle) * radius * 0.72 + bob) - 8
            )

            // Stagger each crumb's vacuum suction into Chuck's mouth between u = 0.28 and u = 0.66
            let startU = 0.24 + Double(i) * 0.045
            let endU = 0.56 + Double(i) * 0.024
            if u >= endU { continue } // Already gobbled!

            let drawPt: CGPoint
            let scale: CGFloat
            let alpha: Double
            if u < startU {
                drawPt = homePt
                scale = 1.0
                alpha = 0.95
            } else {
                let suckT = (u - startU) / (endU - startU)
                let accel = suckT * suckT * (3 - 2 * suckT)
                let ctrl = CGPoint(
                    x: (homePt.x + mouthPoint.x) * 0.5,
                    y: min(homePt.y, mouthPoint.y) - 24
                )
                drawPt = quadBezier(from: homePt, control: ctrl, to: mouthPoint, t: CGFloat(accel))
                scale = CGFloat(max(0.18, 1.0 - 0.82 * accel))
                alpha = max(0.0, 1.0 - 0.65 * accel * accel)

                // Suction motion streak line connecting the crumb toward Chuck's open mouth
                var streak = Path()
                streak.move(to: drawPt)
                let tailT = CGFloat(max(0, accel - 0.16))
                let tailPt = quadBezier(from: homePt, control: ctrl, to: mouthPoint, t: tailT)
                streak.addLine(to: tailPt)
                gc.stroke(
                    streak,
                    with: .color(accent2.opacity(0.55 * alpha)),
                    style: StrokeStyle(lineWidth: 2.2 * scale, lineCap: .round)
                )
            }

            // RFO2 — During trashing (and one hero token per scan cluster), draw the real target app icon spiraling in.
            let isHeroAppToken = targetIcon != nil && (mode == .trashing ? (i % 2 == 0) : (i == 0))
            if isHeroAppToken, let icon = targetIcon {
                drawTargetIconPacket(
                    in: &gc,
                    icon: icon,
                    at: drawPt,
                    scale: scale,
                    rotation: Angle.degrees(Double(i * 22) + elapsed * 95),
                    alpha: alpha,
                    accent2: accent2
                )
            } else {
                drawLeftoverGlyph(
                    in: &gc,
                    at: drawPt,
                    kind: (i + beatIndex) % 3,
                    scale: scale,
                    rotation: Angle.degrees(Double(i * 27) + elapsed * 75),
                    alpha: alpha,
                    accent: accent,
                    accent2: accent2
                )
            }
        }
    }

    private func drawAmbientCluster(
        in gc: inout GraphicsContext,
        anchor: CGPoint,
        seed: Int,
        elapsed: TimeInterval,
        alpha: Double,
        accent: Color,
        accent2: Color
    ) {
        for i in 0..<3 {
            let angle = Double(i) * 2.1 + Double(seed) * 1.3
            let dist = 14.0 + Double(i) * 9.0
            let pt = CGPoint(
                x: anchor.x + CGFloat(cos(angle) * dist),
                y: anchor.y + CGFloat(sin(angle) * dist * 0.72 + sin(elapsed * 5.0 + Double(i)) * 3.0) - 6
            )
            drawLeftoverGlyph(
                in: &gc,
                at: pt,
                kind: (i + seed) % 3,
                scale: 0.82,
                rotation: Angle.degrees(sin(elapsed * 2.5 + Double(i)) * 12),
                alpha: alpha,
                accent: accent,
                accent2: accent2
            )
        }
    }

    // RFO2 — Draws stylized crisp mini leftover tokens (file card, folder chip, glowing cache orb).
    private func drawLeftoverGlyph(
        in gc: inout GraphicsContext,
        at pt: CGPoint,
        kind: Int,
        scale: CGFloat,
        rotation: Angle,
        alpha: Double,
        accent: Color,
        accent2: Color
    ) {
        gc.drawLayer { ctx in
            ctx.translateBy(x: pt.x, y: pt.y)
            ctx.rotate(by: rotation)
            ctx.scaleBy(x: scale, y: scale)
            switch kind {
            case 0:
                // Mini leftover document chip
                let rect = CGRect(x: -6.5, y: -8, width: 13, height: 16)
                let path = Path(roundedRect: rect, cornerRadius: 3)
                ctx.fill(path, with: .color(Color.white.opacity(0.95 * alpha)))
                ctx.stroke(path, with: .color(accent.opacity(0.85 * alpha)), lineWidth: 1.4)
                let bar = Path(roundedRect: CGRect(x: -3.5, y: -3, width: 7, height: 2), cornerRadius: 1)
                ctx.fill(bar, with: .color(accent.opacity(0.75 * alpha)))
                let bar2 = Path(roundedRect: CGRect(x: -3.5, y: 1.5, width: 5, height: 2), cornerRadius: 1)
                ctx.fill(bar2, with: .color(accent2.opacity(0.75 * alpha)))
            case 1:
                // Mini folder tab chip
                let body = Path(roundedRect: CGRect(x: -8, y: -5, width: 16, height: 11), cornerRadius: 3)
                let tab = Path(roundedRect: CGRect(x: -8, y: -7.5, width: 7, height: 4), cornerRadius: 1.5)
                ctx.fill(tab, with: .color(accent.opacity(0.9 * alpha)))
                ctx.fill(body, with: .color(accent2.opacity(0.92 * alpha)))
                ctx.stroke(body, with: .color(Color.white.opacity(0.6 * alpha)), lineWidth: 1)
            default:
                // Glowing cache/cookie orb crumb
                let orb = Path(ellipseIn: CGRect(x: -5.5, y: -5.5, width: 11, height: 11))
                ctx.fill(orb, with: .color(accent2.opacity(0.92 * alpha)))
                let spec = Path(ellipseIn: CGRect(x: -2.8, y: -3.2, width: 3.4, height: 3.4))
                ctx.fill(spec, with: .color(Color.white.opacity(0.85 * alpha)))
            }
        }
    }

    // RFO2 — Draws a mini glowing token of the actual target application spiraling into Chuck's chute.
    private func drawTargetIconPacket(
        in gc: inout GraphicsContext,
        icon: NSImage,
        at pt: CGPoint,
        scale: CGFloat,
        rotation: Angle,
        alpha: Double,
        accent2: Color
    ) {
        let resolved = gc.resolve(Image(nsImage: icon))
        gc.drawLayer { ctx in
            ctx.translateBy(x: pt.x, y: pt.y)
            ctx.rotate(by: rotation)
            ctx.scaleBy(x: scale, y: scale)
            ctx.opacity = alpha
            let halo = Path(ellipseIn: CGRect(x: -12, y: -12, width: 24, height: 24))
            ctx.fill(halo, with: .color(accent2.opacity(0.28)))
            ctx.draw(resolved, in: CGRect(x: -9.5, y: -9.5, width: 19, height: 19))
        }
    }

    // RFO2 — Crisp floating arcade popups rising off Chuck's rim on each chomp impact.
    private func drawArcadeChompPopup(
        in gc: inout GraphicsContext,
        origin: CGPoint,
        seed: Int,
        t: Double,
        accent: Color,
        accent2: Color
    ) {
        let words = mode == .scanning
            ? ["+1", "FOUND!", "PING!", "CHOMP!", "SCAN+"]
            : ["CHOMP!", "GONE!", "ZAP!", "CLEAN!", "POW!"]
        let label = words[((seed % words.count) + words.count) % words.count]
        let rise = CGFloat(14 + 30 * (1 - pow(1 - t, 2)))
        let alpha = t < 0.22 ? (t / 0.22) : max(0, 1 - (t - 0.22) / 0.78)
        let popPoint = CGPoint(x: origin.x + CGFloat(seed % 2 == 0 ? 12 : -12), y: origin.y - rise)
        let text = Text(label)
            .font(.system(size: 11, weight: .black, design: .rounded))
            .foregroundColor(seed % 2 == 0 ? accent2 : accent)
        gc.drawLayer { ctx in
            ctx.opacity = alpha
            ctx.draw(ctx.resolve(text), at: popPoint, anchor: .center)
        }
    }

    private func drawChompBurst(
        in gc: inout GraphicsContext,
        origin: CGPoint,
        seed: Int,
        t: Double,
        accent: Color,
        accent2: Color
    ) {
        let eased = 1.0 - pow(1.0 - t, 3)
        let alpha = max(0, 1.0 - t)

        // Subtle rim puff ring
        let ringR = CGFloat(10 + 30 * eased)
        let ringRect = CGRect(x: origin.x - ringR, y: origin.y - ringR * 0.65, width: ringR * 2, height: ringR * 1.3)
        gc.stroke(
            Path(ellipseIn: ringRect),
            with: .color(accent2.opacity(0.45 * alpha)),
            lineWidth: CGFloat(2.4 * (1 - t))
        )

        // Radial chomp sparks
        for i in 0..<10 {
            let angle = Double(i) * (.pi * 2.0 / 10.0) + Double(seed) * 0.37
            let dist = (14.0 + Double((i * 7 + seed) % 5) * 6.0) * eased
            let px = origin.x + CGFloat(cos(angle) * dist)
            let py = origin.y + CGFloat(sin(angle) * dist * 0.72 + t * t * 14.0)
            let r = CGFloat((3.6 - 2.2 * t) * (i % 2 == 0 ? 1.15 : 0.85))
            let sparkColor = (i % 3 == 0) ? Color.white : (i % 2 == 0 ? accent2 : accent)
            gc.fill(
                Path(ellipseIn: CGRect(x: px - r, y: py - r, width: r * 2, height: r * 2)),
                with: .color(sparkColor.opacity(0.9 * alpha))
            )
        }
    }

    private func drawVictoryConfetti(in gc: inout GraphicsContext, center: CGPoint, vAge: TimeInterval) {
        // Expanding glowing emerald victory wave
        let waveT = min(1.0, vAge / 0.65)
        let waveR = CGFloat(24 + 190 * (1 - pow(1 - waveT, 3)))
        gc.stroke(
            Path(ellipseIn: CGRect(x: center.x - waveR, y: center.y - waveR * 0.62, width: waveR * 2, height: waveR * 1.24)),
            with: .color(ChuckItPalette.successGreen.opacity(0.65 * (1 - waveT))),
            lineWidth: CGFloat(4.5 * (1 - waveT))
        )

        let palette: [Color] = [
            Color(red: 0.12, green: 0.86, blue: 0.46),
            Color(red: 0.34, green: 0.96, blue: 0.62),
            Color(red: 0.99, green: 0.80, blue: 0.16),
            Color(red: 0.22, green: 0.74, blue: 1.0),
            Color.white
        ]

        // 28 high-energy arcade confetti ribbons bursting radially from Chuck
        for i in 0..<28 {
            let angle = Double(i) * (2.0 * .pi / 28.0) + sin(Double(i) * 1.7) * 0.14
            let speed = 135.0 + Double((i * 19) % 7) * 26.0
            let t = min(1.4, vAge)
            let drag = (1.0 - exp(-2.4 * t)) / 2.4
            let px = center.x + CGFloat(cos(angle) * speed * drag)
            let py = center.y - 8 + CGFloat(sin(angle) * speed * 0.72 * drag + 48.0 * t * t)
            let fade = max(0, 1.0 - max(0, vAge - 0.55) / 0.85)
            let spin = Angle.degrees(Double(i * 41) + vAge * (i % 2 == 0 ? 340 : -290))
            let color = palette[i % palette.count]

            gc.drawLayer { ctx in
                ctx.translateBy(x: px, y: py)
                ctx.rotate(by: spin)
                let rect = CGRect(x: -4.5, y: -2.2, width: 9, height: 4.4)
                ctx.fill(Path(roundedRect: rect, cornerRadius: 1.4), with: .color(color.opacity(fade)))
            }
        }
    }
}

// MARK: - HUGE Green Video-Game Victory Overlay Banner

/// RFO2 — Punchy green arcade WINNER-style banner slammed over the stage on scan lock or clean sweep.
struct ChuckVictoryBanner: View {
    let headline: String
    let subline: String?
    let age: TimeInterval

    private var popScale: CGFloat {
        // Spring overshoot curve: 0.42 -> 1.09 -> 0.98 -> 1.00
        let t = min(1.0, age / 0.42)
        if t < 1.0 {
            let inv = 1.0 - t
            return CGFloat(1.0 + 0.18 * exp(-4.8 * t) * sin(t * 11.5) - 0.58 * inv * inv * inv)
        }
        return CGFloat(1.0 + 0.015 * sin(age * 6.0))
    }

    var body: some View {
        ZStack {
            // RFO2 — Rotating soft emerald sunburst glow behind the victory lettering for arcade punch.
            Canvas { gc, size in
                let c = CGPoint(x: size.width * 0.5, y: size.height * 0.48)
                let rayCount = 12
                let spin = age * 0.65
                for i in 0..<rayCount {
                    let a0 = spin + Double(i) * (2.0 * .pi / Double(rayCount))
                    let a1 = a0 + 0.16
                    var ray = Path()
                    ray.move(to: c)
                    ray.addLine(to: CGPoint(x: c.x + CGFloat(cos(a0) * 150), y: c.y + CGFloat(sin(a0) * 90)))
                    ray.addLine(to: CGPoint(x: c.x + CGFloat(cos(a1) * 150), y: c.y + CGFloat(sin(a1) * 90)))
                    ray.closeSubpath()
                    gc.fill(ray, with: .color(Color(red: 0.16, green: 0.92, blue: 0.48).opacity(0.18)))
                }
            }
            .frame(width: 340, height: 140)
            .allowsHitTesting(false)

            VStack(spacing: 5) {
                Text(headline)
                    .font(.system(size: 40, weight: .black, design: .rounded))
                    .tracking(1.6)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(red: 0.92, green: 1.0, blue: 0.94),
                                Color(red: 0.24, green: 0.96, blue: 0.54),
                                Color(red: 0.05, green: 0.76, blue: 0.36)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .shadow(color: Color(red: 0.03, green: 0.28, blue: 0.12).opacity(0.92), radius: 2.5, y: 3)
                    .shadow(color: Color(red: 0.12, green: 0.94, blue: 0.48).opacity(0.72), radius: 16, y: 0)

                if let subline {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.caption.weight(.bold))
                        Text(subline)
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.08, green: 0.68, blue: 0.35),
                                        Color(red: 0.04, green: 0.52, blue: 0.26)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    )
                    .overlay {
                        Capsule().strokeBorder(Color.white.opacity(0.50), lineWidth: 1)
                    }
                    .shadow(color: Color.black.opacity(0.26), radius: 8, y: 3)
                }
            }
        }
        .scaleEffect(popScale)
        .opacity(min(1.0, age / 0.10))
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }
}

// MARK: - 120Hz Arcade Video-Game Health-Bar Status Gauge

/// RFO2 — Segmented video-game health bar with 120Hz liquid fill, specular shimmer sweep,
/// RFO2 — glowing charge tip, and emerald victory flash at 100%.
struct ChuckArcadeHealthBar: View {
    var progress: Double
    var mode: ChuckActivityMode
    var isVictory: Bool = false
    var rightBadge: String? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startedAt = Date()

    private let barHeight: CGFloat = 26
    private let segments = 10

    var body: some View {
        let clamped = max(0, min(1, progress))
        let pct = Int((clamped * 100).rounded())

        VStack(spacing: 7) {
            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: 6) {
                    Image(systemName: isVictory ? "trophy.fill" : (mode == .scanning ? "bolt.fill" : "flame.fill"))
                        .font(.system(size: 11, weight: .black))
                        .foregroundColor(isVictory ? ChuckItPalette.successGreen : mode.primaryAccent)
                    Text(isVictory ? (mode == .scanning ? "ALL FOUND!" : "COMPLETE!!!") : mode.hudLabel)
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .tracking(1.1)
                        .foregroundColor(isVictory ? ChuckItPalette.successGreen : ChuckItPalette.inkSecondary)
                }

                Spacer()

                if let rightBadge {
                    Text(rightBadge)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(ChuckItPalette.inkTertiary)
                }

                Text("\(pct)%")
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(isVictory ? ChuckItPalette.successGreen : ChuckItPalette.inkPrimary)
            }

            TimelineView(.animation(paused: reduceMotion)) { context in
                let elapsed = max(0, context.date.timeIntervalSince(startedAt))
                let shimmerPhase = (elapsed * 0.92).truncatingRemainder(dividingBy: 1.0)
                let pulse = reduceMotion ? 0.0 : (0.5 + 0.5 * sin(elapsed * (mode == .trashing ? 11.2 : 8.0)))

                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    let fillWidth = max(clamped > 0.001 ? 16 : 0, w * CGFloat(clamped))
                    let barShape = RoundedRectangle(cornerRadius: h * 0.5, style: .continuous)

                    ZStack(alignment: .leading) {
                        // Recessed armored game-HUD track
                        barShape
                            .fill(Color(red: 0.09, green: 0.11, blue: 0.16))
                            .overlay {
                                barShape
                                    .strokeBorder(
                                        isVictory
                                            ? ChuckItPalette.successGreen.opacity(0.85)
                                            : Color.white.opacity(0.14),
                                        lineWidth: isVictory ? 2 : 1.25
                                    )
                            }
                            .shadow(
                                color: (isVictory ? ChuckItPalette.successGreen : mode.primaryAccent)
                                    .opacity(isVictory ? 0.45 : (0.14 + 0.08 * pulse)),
                                radius: isVictory ? 14 : 8,
                                y: 2
                            )

                        // RFO2 — Classic video-game trailing "charge boost" ghost extending slightly ahead of the live fill.
                        if !isVictory && clamped > 0.03 && clamped < 0.985 && !reduceMotion {
                            let ghostWidth = min(w - 4, fillWidth + CGFloat(10 + 10 * pulse))
                            barShape
                                .fill(mode.secondaryAccent.opacity(0.32 + 0.14 * pulse))
                                .frame(width: ghostWidth, height: h - 4)
                                .padding(.leading, 2)
                        }

                        // Liquid multi-stop health charge fill
                        if fillWidth > 0 {
                            barShape
                                .fill(fillGradient(for: clamped))
                                .frame(width: fillWidth, height: h - 4)
                                .padding(.leading, 2)
                                .overlay(alignment: .top) {
                                    // Glossy arcade candy-glass top highlight
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [.white.opacity(0.42), .white.opacity(0.05)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .frame(width: max(0, fillWidth - 8), height: (h - 4) * 0.42)
                                        .padding(.top, 2)
                                        .padding(.leading, 2)
                                }
                                .overlay {
                                    // 120Hz diagonal energy shimmer sweeping through the bar
                                    if !reduceMotion {
                                        let sheenX = -w * 0.35 + (w * 1.7) * CGFloat(shimmerPhase)
                                        Rectangle()
                                            .fill(
                                                LinearGradient(
                                                    colors: [.clear, .white.opacity(0.48), .clear],
                                                    startPoint: .leading,
                                                    endPoint: .trailing
                                                )
                                            )
                                            .frame(width: 58, height: h * 2.2)
                                            .rotationEffect(.degrees(20))
                                            .offset(x: sheenX - fillWidth * 0.5)
                                            .frame(width: fillWidth, height: h - 4)
                                            .clipShape(barShape)
                                            .padding(.leading, 2)
                                    }
                                }
                                .overlay(alignment: .trailing) {
                                    // White-hot arcade charge edge tip while filling
                                    if clamped > 0.03 && clamped < 0.995 {
                                        Capsule()
                                            .fill(Color.white.opacity(0.88))
                                            .frame(width: 4, height: h - 8)
                                            .blur(radius: 1.2)
                                            .padding(.trailing, 2)
                                    }
                                }
                        }

                        // Subtle 10-segment video-game HP bar tick notches
                        HStack(spacing: 0) {
                            ForEach(1..<segments, id: \.self) { _ in
                                Spacer()
                                Rectangle()
                                    .fill(Color.black.opacity(0.28))
                                    .frame(width: 1.5, height: h - 6)
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 2)
                        .allowsHitTesting(false)
                    }
                }
                .frame(height: barHeight)
            }
        }
        .frame(maxWidth: 360)
    }

    private func fillGradient(for value: Double) -> LinearGradient {
        if isVictory {
            return LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.72, blue: 0.36),
                    Color(red: 0.16, green: 0.90, blue: 0.48),
                    Color(red: 0.52, green: 1.0, blue: 0.70)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
        switch mode {
        case .scanning:
            return LinearGradient(
                colors: [
                    Color(red: 0.06, green: 0.36, blue: 0.94),
                    Color(red: 0.10, green: 0.64, blue: 0.99),
                    value > 0.72
                        ? Color(red: 0.22, green: 0.94, blue: 0.76)
                        : Color(red: 0.26, green: 0.88, blue: 1.0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        case .trashing:
            return LinearGradient(
                colors: [
                    Color(red: 0.86, green: 0.16, blue: 0.20),
                    Color(red: 0.98, green: 0.46, blue: 0.14),
                    Color(red: 0.99, green: 0.78, blue: 0.16)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
    }
}
