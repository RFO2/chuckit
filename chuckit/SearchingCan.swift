// RFO2 — SearchingCan.swift
// RFO2 — True 120Hz ProMotion App Muncher character theater, arcade video-game health bar,
// RFO2 — and celebratory victory overlays shared by scanning and deletion screens.
// RFO2 — Scanning choreographs Detective Chuck sweeping volumetric binocular beams, spotting
// RFO2 — Finder folders & .plist files, grabbing overflowing piles, and building an Evidence Stack.
// RFO2 — Deletion unleashes Hungry Monster Chuck with big expressive eyes and big sharp white teeth
// RFO2 — devouring real file piles & target app icons with billowing cartoon smoke, sparks, and popups.
// RFO2 — See DEVELOPMENT.md for the full workflow and file map.

import AppKit
import SwiftUI

/// RFO2 — Visual mood for the 120Hz App Muncher stage and segmented arcade status gauge.
enum ChuckActivityMode {
    case scanning
    case trashing

    var beatDuration: TimeInterval {
        switch self {
        case .scanning: return 3.10
        case .trashing: return 0.78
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
        case .scanning: return Color(red: 0.16, green: 0.82, blue: 1.0)
        case .trashing: return Color(red: 1.0, green: 0.64, blue: 0.18)
        }
    }

    var hudLabel: String {
        switch self {
        case .scanning: return "SCAN POWER"
        case .trashing: return "MUNCH POWER"
        }
    }
}

/// RFO2 — Shared 120Hz ProMotion App Muncher cinema stage for scanning and Trash screens.
/// RFO2 — Honors Reduce Motion with a calm centered monster pose and zero active timeline work.
struct ChuckItSearchingCan: View {
    var mode: ChuckActivityMode = .scanning
    // RFO2 — Target app icon drawn peeking in hidden drawers and spiraling straight into Chuck's jaw.
    var targetIcon: NSImage? = nil
    // RFO2 — Optional live scan/munch telemetry so the physical file pile reflects real progress.
    var foundCount: Int = 0
    var progress: Double = 0
    var isVictory: Bool = false
    var victoryHeadline: String? = nil
    var victorySubline: String? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startedAt = Date()
    @State private var victoryStartedAt: Date? = nil

    private let stageWidth: CGFloat = 412
    private let stageHeight: CGFloat = 228
    private let baseMonsterSize: CGFloat = 114

    // RFO2 — 6 balanced arena sectors for omnidirectional App Muncher deletion lunges.
    private static let munchWaypoints: [CGPoint] = [
        CGPoint(x: -116, y: 12),
        CGPoint(x: 114, y: -12),
        CGPoint(x: -102, y: -22),
        CGPoint(x: 118, y: 20),
        CGPoint(x: -120, y: 26),
        CGPoint(x: 96, y: -20)
    ]

    private static let folderLabels = ["Caches", "Support", "Prefs", "Logs", "Data", "Saved"]
    private static let docTags = [".plist", ".bom", ".plist", ".log"]

    var body: some View {
        Group {
            if reduceMotion {
                reducedMotionStage
            } else {
                TimelineView(.animation) { context in
                    let elapsed = max(0, context.date.timeIntervalSince(startedAt))
                    let victoryAge = victoryStartedAt.map { max(0, context.date.timeIntervalSince($0)) }
                    let frame = evaluateFrame(elapsed: elapsed, victoryAge: victoryAge)

                    ZStack {
                        // RFO2 — Back layer: arcade backdrop, blueprint grid, sonar rings, binocular beams,
                        // RFO2 — hidden discovery drawers, Evidence Pile, ambient feast piles, and contact shadow.
                        Canvas { gc, size in
                            drawStageBackdrop(
                                in: &gc,
                                size: size,
                                elapsed: elapsed,
                                frame: frame,
                                victoryAge: victoryAge
                            )
                        }

                        // RFO2 — Hero App Muncher cute monster character driven analytically at 120Hz.
                        ChuckMonsterFigure(
                            pose: frame.pose,
                            size: baseMonsterSize,
                            facingLeft: frame.facingLeft,
                            tilt: frame.tilt,
                            yaw: frame.yaw,
                            pitch: frame.pitch,
                            squashX: frame.squashX * frame.scale,
                            squashY: frame.squashY * frame.scale,
                            mouthGlow: frame.mouthGlow,
                            mouthGlowStrength: frame.mouthGlowStrength
                        )
                        .shadow(
                            color: (isVictory ? ChuckItPalette.successGreen : mode.primaryAccent)
                                .opacity(isVictory ? 0.36 : 0.22),
                            radius: isVictory ? 18 : 11,
                            y: 5
                        )
                        .offset(x: frame.position.x, y: frame.position.y + frame.hopOffset)

                        // RFO2 — Front layer: foreground flying Mac folders/.plist/app-icon streams diving into
                        // RFO2 — Chuck's sharp-toothed jaw, billowing smoke puffs, lightning sparks, popups & confetti.
                        Canvas { gc, size in
                            drawStageForeground(
                                in: &gc,
                                size: size,
                                elapsed: elapsed,
                                frame: frame,
                                victoryAge: victoryAge
                            )
                        }
                        .allowsHitTesting(false)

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
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(
                                (isVictory ? ChuckItPalette.successGreen : mode.primaryAccent)
                                    .opacity(ChuckTheme.current.isDark ? 0.24 : 0.14),
                                lineWidth: 1
                            )
                    }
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
        // RFO2 — Tasteful beat-synced audio micro-cues (auto-cancelled on victory or exit, honors Sound Effects toggle).
        .task(id: "\(mode)-\(isVictory)-\(reduceMotion)") {
            guard !reduceMotion, !isVictory else { return }
            let period = mode.beatDuration
            let triggerPhase: Double = (mode == .scanning) ? 0.34 : 0.57
            var nextBeat = 0
            while !Task.isCancelled {
                let elapsed = max(0, Date().timeIntervalSince(startedAt))
                let targetTime = (Double(nextBeat) + triggerPhase) * period
                if targetTime > elapsed {
                    try? await Task.sleep(for: .seconds(targetTime - elapsed))
                    guard !Task.isCancelled else { return }
                    if mode == .scanning {
                        ChuckMotion.spotPing()
                    } else {
                        ChuckMotion.chompSnap()
                        ChuckMotion.tap()
                    }
                }
                nextBeat += 1
            }
        }
        .accessibilityHidden(true)
    }

    private var reducedMotionStage: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(
                    (isVictory ? ChuckItPalette.successGreen : mode.primaryAccent)
                        .opacity(ChuckTheme.current.isDark ? 0.14 : 0.08)
                )
            ChuckMonsterFigure(
                pose: isVictory ? .victory : (mode == .scanning ? .scout : .gobbleOpen),
                size: 132
            )
            if isVictory, let headline = victoryHeadline {
                ChuckVictoryBanner(headline: headline, subline: victorySubline, age: 1.0)
            }
        }
        .frame(width: stageWidth, height: stageHeight)
    }

    // MARK: - 120Hz Analytic Motion Choreography

    private struct StageFrame {
        var pose: ChuckMonsterPose
        var position: CGPoint
        var hopOffset: CGFloat
        var tilt: Double
        var yaw: Double
        var pitch: Double
        var squashX: CGFloat
        var squashY: CGFloat
        var scale: CGFloat
        var facingLeft: Bool
        var mouthGlow: Color
        var mouthGlowStrength: Double
        var beatIndex: Int
        var beatPhase: Double
        // RFO2 — Scanning-specific telemetry
        var targetIsLeft: Bool
        var spotPoint: CGPoint
        var beamStrength: Double
        var lockStrength: Double
        var pileBounce: Double
        // RFO2 — Trashing-specific telemetry
        var fromPoint: CGPoint
        var toPoint: CGPoint
        var controlPoint: CGPoint
        var isChompImpact: Bool
    }

    private func easeSmooth(_ x: Double) -> Double {
        let t = max(0, min(1, x))
        return t * t * t * (t * (t * 6 - 15) + 10)
    }

    private func munchWaypoint(at index: Int) -> CGPoint {
        let list = Self.munchWaypoints
        let wrapped = ((index % list.count) + list.count) % list.count
        return list[wrapped]
    }

    private func bezierControl(from a: CGPoint, to b: CGPoint, index: Int) -> CGPoint {
        let mid = CGPoint(x: (a.x + b.x) * 0.5, y: (a.y + b.y) * 0.5)
        let dx = b.x - a.x
        let dy = b.y - a.y
        let sign: CGFloat = (index % 2 == 0) ? 1 : -1
        return CGPoint(
            x: mid.x - dy * 0.18 * sign,
            y: mid.y + dx * 0.10 * sign - 14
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

    private func evaluateFrame(elapsed: TimeInterval, victoryAge: TimeInterval?) -> StageFrame {
        if let vAge = victoryAge {
            return evaluateVictoryFrame(elapsed: elapsed, vAge: vAge)
        }
        switch mode {
        case .scanning:
            return evaluateScanFrame(elapsed: elapsed)
        case .trashing:
            return evaluateMunchFrame(elapsed: elapsed)
        }
    }

    // RFO2 — Celebratory starry-eyed victory jump centered over the stage.
    private func evaluateVictoryFrame(elapsed: TimeInterval, vAge: TimeInterval) -> StageFrame {
        let hopCycle = min(1.0, max(0.0, vAge / 0.58))
        let primaryHop = -28.0 * sin(hopCycle * .pi) * exp(-1.1 * hopCycle)
        let idleCheerBob = vAge > 0.58 ? -5.0 * abs(sin((vAge - 0.58) * 5.2)) : 0
        let bounce = exp(-5.5 * vAge) * sin(18.0 * vAge)
        return StageFrame(
            pose: .victory,
            position: CGPoint(x: 0, y: 12),
            hopOffset: CGFloat(primaryHop + idleCheerBob),
            tilt: Double(bounce * 8.0),
            yaw: Double(sin(vAge * 8.0) * 10.0 * exp(-2.2 * vAge)),
            pitch: 0,
            squashX: CGFloat(1.0 - 0.08 * bounce),
            squashY: CGFloat(1.0 + 0.10 * bounce),
            scale: 1.12,
            facingLeft: false,
            mouthGlow: ChuckItPalette.successGreen,
            mouthGlowStrength: 0.45,
            beatIndex: Int(elapsed / mode.beatDuration),
            beatPhase: 1.0,
            targetIsLeft: false,
            spotPoint: .zero,
            beamStrength: 0,
            lockStrength: 0,
            pileBounce: max(0, sin(min(1, vAge / 0.35) * .pi)),
            fromPoint: .zero,
            toPoint: .zero,
            controlPoint: .zero,
            isChompImpact: false
        )
    }

    // RFO2 — Act 1 (Scanning): Hand-over-eyes high & low lookout -> binocular lock-on -> dash & grab pile -> haul to Evidence Stack.
    private func evaluateScanFrame(elapsed: TimeInterval) -> StageFrame {
        let duration = mode.beatDuration
        let rawBeat = elapsed / duration
        let beatIndex = Int(floor(rawBeat))
        let u = rawBeat - floor(rawBeat)

        let targetIsLeft = (beatIndex % 2 == 0)
        let dir: CGFloat = targetIsLeft ? -1 : 1
        let homeX: CGFloat = -dir * 24
        let grabX: CGFloat = dir * 118
        let dropX: CGFloat = dir * 32
        let baseY: CGFloat = 16
        let spotPoint = CGPoint(x: dir * 144, y: 20)

        var pose: ChuckMonsterPose = .lookHighRight
        var pos = CGPoint(x: homeX, y: baseY)
        var hop: CGFloat = 0
        var tilt: Double = 0
        var yaw: Double = 0
        var pitch: Double = 0
        var squashX: CGFloat = 1
        var squashY: CGFloat = 1
        var scale: CGFloat = 1.0
        var facingLeft = false
        var beamStrength = 0.0
        var lockStrength = 0.0
        var pileBounce = 0.0

        if u < 0.24 {
            // RFO2 — Phase A1: Hand-over-eyes lookout sweeping high on the opposite side, then crouching low toward the target!
            let lookT = u / 0.24
            facingLeft = false
            if lookT < 0.50 {
                let s = lookT / 0.50
                let sway = sin(s * .pi)
                pose = targetIsLeft ? .lookHighRight : .lookHighLeft
                pos = CGPoint(x: homeX - dir * CGFloat(8.0 * sway), y: baseY - 2)
                hop = CGFloat(-3.5 * sway)
                tilt = Double(-dir) * (4.5 + 2.5 * sway)
                yaw = Double(-dir) * (14.0 + 6.0 * sway)
                pitch = -8.5
                squashX = CGFloat(0.99)
                squashY = CGFloat(1.02)
            } else {
                let s = (lookT - 0.50) / 0.50
                let sway = sin(s * .pi)
                pose = targetIsLeft ? .lookLowLeft : .lookLowRight
                pos = CGPoint(x: homeX + dir * CGFloat(12.0 * easeSmooth(s)), y: baseY + 3)
                hop = CGFloat(-4.5 * sin(min(1, s * 2.2) * .pi))
                tilt = Double(dir) * (6.0 + 2.5 * sway)
                yaw = Double(dir) * (13.0 + 5.0 * sway)
                pitch = 8.0
                squashX = CGFloat(1.04)
                squashY = CGFloat(0.96)
            }
        } else if u < 0.46 {
            // RFO2 — Phase A2: Detective raises binoculars with volumetric cyan beams and locks onto the spotted file pile!
            pose = .scout
            let scoutT = (u - 0.24) / 0.22
            facingLeft = targetIsLeft
            let creepX = homeX + dir * CGFloat(12.0 + easeSmooth(scoutT) * 10.0)
            pos = CGPoint(x: creepX, y: baseY)
            beamStrength = scoutT < 0.16 ? (scoutT / 0.16) : 1.0
            hop = CGFloat(-3.0 * abs(sin(scoutT * .pi * 2.0)))
            tilt = Double((facingLeft ? -1 : 1) * (3.5 + 3.0 * sin(scoutT * .pi * 2.0)))

            if u >= 0.32 {
                // RFO2 — Target spotted! Excited anticipation hop + golden lock-on reticle!
                let lockT = (u - 0.32) / 0.14
                lockStrength = sin(min(1, lockT) * .pi)
                hop = CGFloat(-13.0 * sin(lockT * .pi))
                squashX = CGFloat(1.0 - 0.06 * sin(lockT * .pi))
                squashY = CGFloat(1.0 + 0.08 * sin(lockT * .pi))
                scale = 1.03
            }
        } else if u < 0.66 {
            // RFO2 — Phase B: Athletic dash out to the spotted hidden file cluster!
            let dashT = (u - 0.46) / 0.20
            let eased = easeSmooth(dashT)
            pos = CGPoint(x: homeX + dir * 22 + (grabX - (homeX + dir * 22)) * CGFloat(eased), y: baseY)
            let speed = sin(dashT * .pi)
            hop = CGFloat(-12.0 * abs(sin(dashT * .pi * 2.0)))
            tilt = Double(dir) * 14.0 * speed
            yaw = Double(dir) * 14.0 * speed
            squashX = CGFloat(1.0 + 0.07 * speed)
            squashY = CGFloat(1.0 - 0.05 * speed)
            // RFO2 — Switch into happy toothy file-grabbing pose right as he scoops up the cluster!
            if dashT > 0.62 {
                pose = targetIsLeft ? .grabLeft : .grabRight
                facingLeft = false
                scale = 1.05
            } else {
                pose = .scout
                facingLeft = targetIsLeft
            }
            lockStrength = max(0, 1.0 - dashT * 1.8)
        } else if u < 0.89 {
            // RFO2 — Phase C: Hauling the overflowing armful of Mac folders & .plist sheets back to center Evidence Pile!
            let haulT = (u - 0.66) / 0.23
            let eased = easeSmooth(haulT)
            pos = CGPoint(x: grabX + (dropX - grabX) * CGFloat(eased), y: baseY)
            // RFO2 — Hauling from LEFT (-118 -> -32) moves RIGHT => use .grabRight; from RIGHT moves LEFT => .grabLeft!
            pose = targetIsLeft ? .grabRight : .grabLeft
            facingLeft = false
            let strideBob = abs(sin(haulT * .pi * 3.0))
            hop = CGFloat(-9.0 * strideBob)
            tilt = Double(-dir) * (8.5 + 3.5 * sin(haulT * .pi * 6.0))
            yaw = Double(-dir) * 10.0 * sin(haulT * .pi)
            squashX = CGFloat(1.0 + 0.05 * (1.0 - strideBob))
            squashY = CGFloat(1.0 - 0.04 * (1.0 - strideBob))
            scale = 1.06
        } else {
            // RFO2 — Phase D: Toss onto growing Evidence Pile + spring bounce into next hand-over-eyes sweep!
            let tossT = (u - 0.89) / 0.11
            let settle = easeSmooth(tossT)
            let nextHomeX = dir * 24
            pos = CGPoint(x: dropX + (nextHomeX - dropX) * CGFloat(settle), y: baseY)
            pose = tossT < 0.45 ? (targetIsLeft ? .grabRight : .grabLeft) : (targetIsLeft ? .lookHighLeft : .lookHighRight)
            facingLeft = false
            pileBounce = sin(tossT * .pi)
            let damp = exp(-4.0 * tossT) * sin(tossT * .pi * 2.0)
            squashX = CGFloat(1.0 + 0.10 * damp)
            squashY = CGFloat(1.0 - 0.09 * damp)
            hop = CGFloat(-6.0 * sin(tossT * .pi))
        }

        return StageFrame(
            pose: pose,
            position: pos,
            hopOffset: hop,
            tilt: tilt,
            yaw: yaw,
            pitch: pitch,
            squashX: squashX,
            squashY: squashY,
            scale: scale,
            facingLeft: facingLeft,
            mouthGlow: ChuckItPalette.mascotBlue,
            mouthGlowStrength: lockStrength * 0.4,
            beatIndex: beatIndex,
            beatPhase: u,
            targetIsLeft: targetIsLeft,
            spotPoint: spotPoint,
            beamStrength: beamStrength,
            lockStrength: lockStrength,
            pileBounce: pileBounce,
            fromPoint: .zero,
            toPoint: .zero,
            controlPoint: .zero,
            isChompImpact: false
        )
    }

    // RFO2 — Act 2 (Trashing): Omnidirectional big-eyed sharp-toothed lunge -> suction -> BIG CHOMP SLAM!
    private func evaluateMunchFrame(elapsed: TimeInterval) -> StageFrame {
        let duration = mode.beatDuration
        let rawBeat = elapsed / duration
        let beatIndex = Int(floor(rawBeat))
        let u = rawBeat - floor(rawBeat)

        let from = munchWaypoint(at: beatIndex)
        let to = munchWaypoint(at: beatIndex + 1)
        let ctrl = bezierControl(from: from, to: to, index: beatIndex)

        let dashFraction = min(1.0, u / 0.56)
        let easedDash = easeSmooth(dashFraction)
        let pos = quadBezier(from: from, control: ctrl, to: to, t: CGFloat(easedDash))
        let tangent = quadBezierTangent(from: from, control: ctrl, to: to, t: CGFloat(easedDash))

        let speedEnvelope = u < 0.56 ? sin(dashFraction * .pi) : 0
        let vx = Double(tangent.x) * speedEnvelope
        let tilt = max(-16, min(16, vx * 0.055))
        let yaw = max(-22, min(22, vx * 0.08))

        let isChompImpact = (u >= 0.56 && u < 0.84)
        let pose: ChuckMonsterPose = isChompImpact ? .gobbleChomp : .gobbleOpen
        let facingLeft = (to.x - from.x) < 0 && !isChompImpact

        var hop: CGFloat = CGFloat(-13.0 * speedEnvelope)
        var squashX: CGFloat = 1.0 + CGFloat(0.05 * speedEnvelope)
        var squashY: CGFloat = 1.0 - CGFloat(0.03 * speedEnvelope)
        var scale: CGFloat = 1.02 + CGFloat(0.11 * sin(dashFraction * .pi * 0.85))
        var mouthGlowStrength = u < 0.56 ? (0.35 + 0.65 * easeSmooth(dashFraction)) : 0.0

        if u >= 0.56 {
            let s = (u - 0.56) / 0.44
            let damp = exp(-6.2 * s) * sin(14.0 * s)
            squashX = CGFloat(1.0 + 0.22 * damp)
            squashY = CGFloat(1.0 - 0.19 * damp)
            hop = CGFloat(-8.0 * max(0, sin(s * .pi * 1.4)) * exp(-2.2 * s))
            scale = isChompImpact ? 1.08 : 1.03
            mouthGlowStrength = isChompImpact ? max(0, 0.5 * (1.0 - (u - 0.56) / 0.28)) : 0.25
        }

        // RFO2 — Subtle 2.5D depth scaling
        let yNorm = max(-1, min(1, Double(pos.y) / 36.0))
        let depthScale = CGFloat(0.95 + 0.11 * ((yNorm + 1.0) * 0.5))

        return StageFrame(
            pose: pose,
            position: pos,
            hopOffset: hop,
            tilt: tilt,
            yaw: yaw,
            pitch: 0,
            squashX: squashX,
            squashY: squashY,
            scale: scale * depthScale,
            facingLeft: facingLeft,
            mouthGlow: Color(red: 1.0, green: 0.42, blue: 0.22),
            mouthGlowStrength: mouthGlowStrength,
            beatIndex: beatIndex,
            beatPhase: u,
            targetIsLeft: to.x < 0,
            spotPoint: to,
            beamStrength: 0,
            lockStrength: 0,
            pileBounce: 0,
            fromPoint: from,
            toPoint: to,
            controlPoint: ctrl,
            isChompImpact: isChompImpact
        )
    }

    // MARK: - GPU 120Hz Back Layer Rendering

    private func drawStageBackdrop(
        in gc: inout GraphicsContext,
        size: CGSize,
        elapsed: TimeInterval,
        frame: StageFrame,
        victoryAge: TimeInterval?
    ) {
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.54)
        let accent = isVictory ? ChuckItPalette.successGreen : mode.primaryAccent
        let accent2 = isVictory ? Color(red: 0.30, green: 0.96, blue: 0.60) : mode.secondaryAccent
        let isDark = ChuckTheme.current.isDark

        // RFO2 — 1. Deep tactile arcade stage fill + radial aura
        let bgRect = CGRect(origin: .zero, size: size)
        if isDark {
            gc.fill(
                Path(roundedRect: bgRect, cornerRadius: 20),
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 0.055, green: 0.075, blue: 0.135),
                        Color(red: 0.038, green: 0.052, blue: 0.098)
                    ]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )
        }
        gc.fill(
            Path(roundedRect: bgRect, cornerRadius: 20),
            with: .radialGradient(
                Gradient(colors: [
                    accent.opacity(isVictory ? 0.28 : (isDark ? 0.20 : 0.12)),
                    accent.opacity(isDark ? 0.05 : 0.03),
                    Color.clear
                ]),
                center: center,
                startRadius: 10,
                endRadius: size.width * 0.58
            )
        )

        // RFO2 — 2. Subtle App-Muncher tactical blueprint grid lines
        let gridOpacity = isDark ? 0.055 : 0.045
        let gridColor = isDark ? Color(red: 0.55, green: 0.78, blue: 1.0).opacity(gridOpacity) : Color.black.opacity(gridOpacity)
        var gridPath = Path()
        var gx: CGFloat = 26
        while gx < size.width {
            gridPath.move(to: CGPoint(x: gx, y: 0))
            gridPath.addLine(to: CGPoint(x: gx, y: size.height))
            gx += 26
        }
        var gy: CGFloat = 26
        while gy < size.height {
            gridPath.move(to: CGPoint(x: 0, y: gy))
            gridPath.addLine(to: CGPoint(x: size.width, y: gy))
            gy += 26
        }
        gc.stroke(gridPath, with: .color(gridColor), lineWidth: 1)

        // RFO2 — 3. Concentric 120Hz sonar/arcade rings
        for ringIndex in 0..<3 {
            let phase = (elapsed * (mode == .trashing ? 0.90 : 0.55) + Double(ringIndex) / 3.0)
                .truncatingRemainder(dividingBy: 1.0)
            let rx = 30 + phase * 168
            let ry = 16 + phase * 80
            let ringRect = CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2)
            gc.stroke(
                Path(ellipseIn: ringRect),
                with: .color(accent.opacity((1.0 - phase) * (isVictory ? 0.34 : 0.20))),
                lineWidth: 1.2
            )
        }

        // RFO2 — 4. Mode-specific back-layer props
        if mode == .scanning {
            // RFO2 — Volumetric twin cyan binocular searchlight beams!
            if victoryAge == nil && frame.beamStrength > 0.02 {
                drawBinocularBeams(
                    in: &gc,
                    center: center,
                    frame: frame,
                    elapsed: elapsed,
                    accent2: accent2
                )
            }

            // RFO2 — Growing center-back Evidence Pile of discovered Mac folders & .plist files!
            let pileCount = max(2, min(11, 2 + frame.beatIndex * 2 + min(foundCount / 2, 6)))
            drawEvidenceMountain(
                in: &gc,
                anchor: CGPoint(x: center.x, y: center.y + 44),
                count: pileCount,
                bounce: frame.pileBounce,
                elapsed: elapsed
            )

            // RFO2 — Hidden discovery spot on the active left/right edge waiting to be scooped!
            if victoryAge == nil && frame.beatPhase < 0.62 {
                let spotCanvas = CGPoint(x: center.x + frame.spotPoint.x, y: center.y + frame.spotPoint.y)
                let lit = frame.beatPhase >= 0.28
                let alpha = frame.beatPhase < 0.54 ? 1.0 : max(0, 1.0 - (frame.beatPhase - 0.54) / 0.08)
                drawHiddenDiscoveryCluster(
                    in: &gc,
                    anchor: spotCanvas,
                    seed: frame.beatIndex,
                    lit: lit,
                    lockStrength: frame.lockStrength,
                    alpha: alpha,
                    elapsed: elapsed,
                    accent2: accent2
                )
            }
        } else if victoryAge == nil {
            // RFO2 — Trashing mode: waiting feast piles on other arena corners shrink cleanly as progress approaches 100%!
            let remainingFactor = max(0.0, 1.0 - progress * 0.92)
            if remainingFactor > 0.12 {
                let nextPt = munchWaypoint(at: frame.beatIndex + 2)
                drawWaitingFeastPile(
                    in: &gc,
                    anchor: CGPoint(x: center.x + nextPt.x, y: center.y + nextPt.y + 8),
                    seed: frame.beatIndex + 2,
                    alpha: min(0.92, remainingFactor * 1.15),
                    elapsed: elapsed
                )
            }
            if remainingFactor > 0.35 {
                let farPt = munchWaypoint(at: frame.beatIndex + 4)
                drawWaitingFeastPile(
                    in: &gc,
                    anchor: CGPoint(x: center.x + farPt.x, y: center.y + farPt.y + 8),
                    seed: frame.beatIndex + 4,
                    alpha: min(0.65, remainingFactor * 0.85),
                    elapsed: elapsed
                )
            }

            // RFO2 — Velocity motion trail behind Chuck while lunging
            if frame.beatPhase < 0.62 {
                let steps = 8
                let dashNow = min(1.0, frame.beatPhase / 0.56)
                for i in 1...steps {
                    let sampleU = max(0, dashNow - Double(i) * 0.04)
                    let eased = easeSmooth(sampleU)
                    let pt = quadBezier(from: frame.fromPoint, control: frame.controlPoint, to: frame.toPoint, t: CGFloat(eased))
                    let canvasPt = CGPoint(x: center.x + pt.x, y: center.y + pt.y)
                    let frac = 1.0 - Double(i) / Double(steps + 1)
                    let r = CGFloat(24 * frac)
                    gc.fill(
                        Path(ellipseIn: CGRect(x: canvasPt.x - r, y: canvasPt.y - r * 0.65, width: r * 2, height: r * 1.3)),
                        with: .color(accent2.opacity(0.16 * frac * frac))
                    )
                }
            }
        }

        // RFO2 — 5. Grounded contact shadow tracking Chuck's exact 120Hz (x, y) & hop height
        let chuckCenter = CGPoint(x: center.x + frame.position.x, y: center.y + frame.position.y)
        let shadowLift = max(0, -frame.hopOffset)
        let shadowScale = max(0.65, 1.0 - shadowLift / 88.0) * frame.scale
        let shadowW = 78 * shadowScale
        let shadowH = 15 * shadowScale
        let shadowRect = CGRect(
            x: chuckCenter.x - shadowW * 0.5,
            y: chuckCenter.y + 46 * frame.scale - shadowH * 0.5,
            width: shadowW,
            height: shadowH
        )
        gc.fill(
            Path(ellipseIn: shadowRect),
            with: .color(Color.black.opacity((isDark ? 0.42 : 0.16) * Double(shadowScale)))
        )
    }

    // MARK: - GPU 120Hz Foreground Layer Rendering

    private func drawStageForeground(
        in gc: inout GraphicsContext,
        size: CGSize,
        elapsed: TimeInterval,
        frame: StageFrame,
        victoryAge: TimeInterval?
    ) {
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.54)
        let accent = isVictory ? ChuckItPalette.successGreen : mode.primaryAccent
        let accent2 = isVictory ? Color(red: 0.30, green: 0.96, blue: 0.60) : mode.secondaryAccent
        let chuckCenter = CGPoint(x: center.x + frame.position.x, y: center.y + frame.position.y + frame.hopOffset)

        if let vAge = victoryAge {
            drawVictoryConfetti(in: &gc, center: center, vAge: vAge)
            return
        }

        if mode == .scanning {
            // RFO2 — Optical star-glint flash on Chuck's binocular lenses right on target lock-on!
            if frame.lockStrength > 0.05 && frame.pose == .scout {
                let dir: CGFloat = frame.facingLeft ? -1 : 1
                let lensPt = CGPoint(x: chuckCenter.x + dir * 24, y: chuckCenter.y - 20)
                drawStarGlint(in: &gc, at: lensPt, radius: CGFloat(14 * frame.lockStrength), color: Color.white.opacity(0.95 * frame.lockStrength))
                drawStarGlint(in: &gc, at: CGPoint(x: lensPt.x - dir * 10, y: lensPt.y + 3), radius: CGFloat(9 * frame.lockStrength), color: accent2.opacity(0.9 * frame.lockStrength))
            }

            // RFO2 — Cartoon speed-dust puffs behind Chuck's shoes during sprint!
            if frame.beatPhase >= 0.46 && frame.beatPhase < 0.68 {
                let dustT = (frame.beatPhase - 0.46) / 0.22
                let dir: CGFloat = frame.targetIsLeft ? -1 : 1
                let footPt = CGPoint(x: chuckCenter.x - dir * 24, y: chuckCenter.y + 38)
                drawSmokePuffs(in: &gc, origin: footPt, seed: frame.beatIndex, t: dustT, tint: Color.white.opacity(0.55), count: 4)
            }

            // RFO2 — Files flying into the Evidence Pile + comic FOUND! callout on toss!
            if frame.beatPhase >= 0.86 {
                let popT = min(1.0, (frame.beatPhase - 0.86) / 0.14)
                let pileTop = CGPoint(x: center.x, y: center.y + 20)
                drawArcadePopup(
                    in: &gc,
                    origin: pileTop,
                    seed: frame.beatIndex,
                    t: popT,
                    words: ["FOUND!", "+3 FILES!", "PLIST!", "CACHE!", "GOT EM!"],
                    accent: accent,
                    accent2: accent2
                )
            }
        } else {
            // RFO2 — TRASHING MODE: Spiraling real Finder folders, .plist sheets, and target app icon diving into his toothed jaw!
            let jawPoint = CGPoint(x: chuckCenter.x, y: chuckCenter.y - 14 * frame.scale)
            let targetCanvas = CGPoint(x: center.x + frame.toPoint.x, y: center.y + frame.toPoint.y)

            drawMunchSuctionCluster(
                in: &gc,
                targetPoint: targetCanvas,
                jawPoint: jawPoint,
                beatIndex: frame.beatIndex,
                u: frame.beatPhase,
                elapsed: elapsed,
                accent: accent,
                accent2: accent2
            )

            // RFO2 — Billowing cartoon smoke plumes, electric lightning sparks, paper crumbs, and CHOMP! popups!
            if frame.beatPhase >= 0.55 {
                let burstT = min(1.0, (frame.beatPhase - 0.55) / 0.42)
                drawSmokePuffs(
                    in: &gc,
                    origin: CGPoint(x: jawPoint.x, y: jawPoint.y - 4),
                    seed: frame.beatIndex,
                    t: burstT,
                    tint: Color(red: 0.84, green: 0.92, blue: 1.0).opacity(0.65),
                    count: 6
                )
                drawChompSparksAndCrumbs(
                    in: &gc,
                    origin: jawPoint,
                    seed: frame.beatIndex,
                    t: burstT,
                    accent: accent,
                    accent2: accent2
                )
                drawArcadePopup(
                    in: &gc,
                    origin: CGPoint(x: jawPoint.x, y: jawPoint.y - 24),
                    seed: frame.beatIndex,
                    t: burstT,
                    words: ["CHOMP!", "NOM!", "GULP!", "CRUNCH!", "MUNCH!"],
                    accent: Color(red: 1.0, green: 0.84, blue: 0.24),
                    accent2: Color(red: 0.24, green: 0.90, blue: 1.0)
                )
            }
        }
    }

    // MARK: - Binocular Beams & Discovery Props

    private func drawBinocularBeams(
        in gc: inout GraphicsContext,
        center: CGPoint,
        frame: StageFrame,
        elapsed: TimeInterval,
        accent2: Color
    ) {
        let dir: CGFloat = frame.facingLeft ? -1 : 1
        let chuckCenter = CGPoint(x: center.x + frame.position.x, y: center.y + frame.position.y + frame.hopOffset)
        let lensOrigin = CGPoint(x: chuckCenter.x + dir * 24, y: chuckCenter.y - 18)
        let sweepY = CGFloat(sin(elapsed * 5.2) * 18) * CGFloat(1.0 - frame.lockStrength * 0.75)
        let endX = lensOrigin.x + dir * 165
        let endCenterY = lensOrigin.y + 18 + sweepY

        var cone = Path()
        cone.move(to: CGPoint(x: lensOrigin.x, y: lensOrigin.y - 8))
        cone.addLine(to: CGPoint(x: endX, y: endCenterY - 46))
        cone.addLine(to: CGPoint(x: endX, y: endCenterY + 52))
        cone.addLine(to: CGPoint(x: lensOrigin.x, y: lensOrigin.y + 8))
        cone.closeSubpath()

        gc.fill(
            cone,
            with: .linearGradient(
                Gradient(colors: [
                    accent2.opacity(0.36 * frame.beamStrength),
                    accent2.opacity(0.14 * frame.beamStrength),
                    Color.clear
                ]),
                startPoint: lensOrigin,
                endPoint: CGPoint(x: endX, y: endCenterY)
            )
        )
    }

    private func drawHiddenDiscoveryCluster(
        in gc: inout GraphicsContext,
        anchor: CGPoint,
        seed: Int,
        lit: Bool,
        lockStrength: Double,
        alpha: Double,
        elapsed: TimeInterval,
        accent2: Color
    ) {
        let popLift = lit ? CGFloat(-6.0 - 4.0 * lockStrength) : 0
        let itemAlpha = alpha * (lit ? 0.98 : 0.44)
        let label = Self.folderLabels[abs(seed) % Self.folderLabels.count]

        // RFO2 — Soft pile ground shadow
        gc.fill(
            Path(ellipseIn: CGRect(x: anchor.x - 32, y: anchor.y + 20, width: 64, height: 11)),
            with: .color(Color.black.opacity(0.24 * alpha))
        )

        drawFinderFolder(
            in: &gc,
            at: CGPoint(x: anchor.x - 10, y: anchor.y + 6 + popLift),
            scale: 0.90,
            rotation: Angle.degrees(-9),
            alpha: itemAlpha,
            label: label
        )
        drawPlistSheet(
            in: &gc,
            at: CGPoint(x: anchor.x + 12, y: anchor.y - 4 + popLift),
            scale: 0.88,
            rotation: Angle.degrees(10),
            alpha: itemAlpha,
            tag: Self.docTags[abs(seed) % Self.docTags.count]
        )
        if let icon = targetIcon {
            drawTargetAppToken(
                in: &gc,
                icon: icon,
                at: CGPoint(x: anchor.x + 2, y: anchor.y + 10 + popLift),
                scale: 0.86,
                rotation: Angle.degrees(sin(elapsed * 4.0) * 6),
                alpha: itemAlpha,
                haloColor: lit ? accent2 : .clear
            )
        }

        // RFO2 — AppZapper-inspired concentric target reticle + golden "!" alert badge when spotted!
        if lit && lockStrength > 0.04 {
            let pulse = CGFloat(1.0 + 0.14 * sin(elapsed * 18.0))
            let r = 28 * pulse
            let retCenter = CGPoint(x: anchor.x + 2, y: anchor.y + 2 + popLift)
            gc.stroke(
                Path(ellipseIn: CGRect(x: retCenter.x - r, y: retCenter.y - r, width: r * 2, height: r * 2)),
                with: .color(accent2.opacity(0.85 * lockStrength)),
                lineWidth: 2
            )
            let innerR = r * 0.56
            gc.stroke(
                Path(ellipseIn: CGRect(x: retCenter.x - innerR, y: retCenter.y - innerR, width: innerR * 2, height: innerR * 2)),
                with: .color(Color.white.opacity(0.75 * lockStrength)),
                lineWidth: 1.2
            )
            // RFO2 — Crisp comic "!" spotter badge above reticle
            let badgePt = CGPoint(x: retCenter.x, y: retCenter.y - r - 11)
            let badgeRect = CGRect(x: badgePt.x - 11, y: badgePt.y - 11, width: 22, height: 22)
            gc.fill(Path(ellipseIn: badgeRect), with: .color(Color(red: 1.0, green: 0.78, blue: 0.14).opacity(lockStrength)))
            gc.stroke(Path(ellipseIn: badgeRect), with: .color(Color(red: 0.04, green: 0.08, blue: 0.16).opacity(lockStrength)), lineWidth: 2)
            let exclaim = Text("!").font(.system(size: 13, weight: .black, design: .rounded)).foregroundColor(Color(red: 0.06, green: 0.09, blue: 0.16))
            gc.draw(gc.resolve(exclaim), at: badgePt, anchor: .center)
        }
    }

    private func drawEvidenceMountain(
        in gc: inout GraphicsContext,
        anchor: CGPoint,
        count: Int,
        bounce: Double,
        elapsed: TimeInterval
    ) {
        let scaleBoost = CGFloat(1.0 + 0.12 * bounce)
        // RFO2 — Grounded shadow under growing Evidence Pile
        gc.fill(
            Path(ellipseIn: CGRect(x: anchor.x - 52 * scaleBoost, y: anchor.y + 12, width: 104 * scaleBoost, height: 14)),
            with: .color(Color.black.opacity(0.24))
        )

        // RFO2 — Deterministic staggered pyramid stack of folders, .plist docs, and mini target app icons
        let offsets: [(CGFloat, CGFloat, Double, Int)] = [
            (-26, 6, -12, 0), (24, 7, 11, 1), (0, 8, -3, 0),
            (-16, -4, -7, 1), (16, -3, 8, 0), (0, -6, 4, 2),
            (-20, -14, -14, 0), (20, -13, 13, 1), (0, -18, -5, 0),
            (-10, -24, 9, 1), (10, -25, -8, 2)
        ]

        let visible = min(count, offsets.count)
        for i in 0..<visible {
            let item = offsets[i]
            let pt = CGPoint(
                x: anchor.x + item.0 * scaleBoost,
                y: anchor.y + item.1 * scaleBoost - CGFloat(bounce * 5.0)
            )
            let rot = Angle.degrees(item.2 + sin(elapsed * 2.5 + Double(i)) * 1.4)
            switch item.3 {
            case 0:
                drawFinderFolder(
                    in: &gc,
                    at: pt,
                    scale: 0.78 * scaleBoost,
                    rotation: rot,
                    alpha: 0.94,
                    label: Self.folderLabels[i % Self.folderLabels.count]
                )
            case 1:
                drawPlistSheet(
                    in: &gc,
                    at: pt,
                    scale: 0.76 * scaleBoost,
                    rotation: rot,
                    alpha: 0.94,
                    tag: Self.docTags[i % Self.docTags.count]
                )
            default:
                if let icon = targetIcon {
                    drawTargetAppToken(
                        in: &gc,
                        icon: icon,
                        at: pt,
                        scale: 0.74 * scaleBoost,
                        rotation: rot,
                        alpha: 0.96,
                        haloColor: ChuckItPalette.mascotBlue
                    )
                } else {
                    drawFinderFolder(in: &gc, at: pt, scale: 0.76, rotation: rot, alpha: 0.92, label: "App")
                }
            }
        }
    }

    // MARK: - Trashing Suction & Feast Props

    private func drawWaitingFeastPile(
        in gc: inout GraphicsContext,
        anchor: CGPoint,
        seed: Int,
        alpha: Double,
        elapsed: TimeInterval
    ) {
        gc.fill(
            Path(ellipseIn: CGRect(x: anchor.x - 24, y: anchor.y + 14, width: 48, height: 9)),
            with: .color(Color.black.opacity(0.20 * alpha))
        )
        drawFinderFolder(
            in: &gc,
            at: CGPoint(x: anchor.x - 8, y: anchor.y + CGFloat(sin(elapsed * 4 + Double(seed)) * 2)),
            scale: 0.76,
            rotation: Angle.degrees(-10),
            alpha: alpha,
            label: Self.folderLabels[abs(seed) % Self.folderLabels.count]
        )
        drawPlistSheet(
            in: &gc,
            at: CGPoint(x: anchor.x + 10, y: anchor.y - 6),
            scale: 0.74,
            rotation: Angle.degrees(12),
            alpha: alpha,
            tag: ".plist"
        )
    }

    private func drawMunchSuctionCluster(
        in gc: inout GraphicsContext,
        targetPoint: CGPoint,
        jawPoint: CGPoint,
        beatIndex: Int,
        u: Double,
        elapsed: TimeInterval,
        accent: Color,
        accent2: Color
    ) {
        for i in 0..<5 {
            let angle = Double(i) * (2.0 * .pi / 5.0) + Double(beatIndex) * 0.95
            let radius = 22.0 + Double((i + beatIndex) % 3) * 12.0
            let bob = sin(elapsed * 7.5 + Double(i) * 1.4) * 4.0
            let homePt = CGPoint(
                x: targetPoint.x + CGFloat(cos(angle) * radius),
                y: targetPoint.y + CGFloat(sin(angle) * radius * 0.68 + bob) - 8
            )

            let startU = 0.16 + Double(i) * 0.045
            let endU = 0.50 + Double(i) * 0.022
            if u >= endU { continue }

            let drawPt: CGPoint
            let scale: CGFloat
            let alpha: Double
            if u < startU {
                drawPt = homePt
                scale = 0.94
                alpha = 0.96
            } else {
                let suckT = (u - startU) / (endU - startU)
                let accel = suckT * suckT * (3 - 2 * suckT)
                let ctrl = CGPoint(
                    x: (homePt.x + jawPoint.x) * 0.5,
                    y: min(homePt.y, jawPoint.y) - 28
                )
                drawPt = quadBezier(from: homePt, control: ctrl, to: jawPoint, t: CGFloat(accel))
                scale = CGFloat(max(0.24, 0.98 - 0.74 * accel))
                alpha = max(0.0, 1.0 - 0.55 * accel * accel)

                // RFO2 — Energetic suction motion-smear streak right into Chuck's sharp-toothed jaw!
                var streak = Path()
                streak.move(to: drawPt)
                let tailPt = quadBezier(from: homePt, control: ctrl, to: jawPoint, t: CGFloat(max(0, accel - 0.20)))
                streak.addLine(to: tailPt)
                gc.stroke(
                    streak,
                    with: .color(accent2.opacity(0.65 * alpha)),
                    style: StrokeStyle(lineWidth: 2.8 * scale, lineCap: .round)
                )
            }

            let isHeroApp = targetIcon != nil && (i == 0 || i == 3)
            if isHeroApp, let icon = targetIcon {
                drawTargetAppToken(
                    in: &gc,
                    icon: icon,
                    at: drawPt,
                    scale: scale * 1.05,
                    rotation: Angle.degrees(Double(i * 25) + elapsed * 130),
                    alpha: alpha,
                    haloColor: accent2
                )
            } else if (i + beatIndex) % 2 == 0 {
                drawFinderFolder(
                    in: &gc,
                    at: drawPt,
                    scale: scale * 0.84,
                    rotation: Angle.degrees(Double(i * 22) + elapsed * 110),
                    alpha: alpha,
                    label: Self.folderLabels[(i + beatIndex) % Self.folderLabels.count]
                )
            } else {
                drawPlistSheet(
                    in: &gc,
                    at: drawPt,
                    scale: scale * 0.84,
                    rotation: Angle.degrees(Double(-i * 26) - elapsed * 120),
                    alpha: alpha,
                    tag: Self.docTags[(i + beatIndex) % Self.docTags.count]
                )
            }
        }
    }

    // MARK: - Authentic macOS File Artifact Drawings

    // RFO2 — Crisp AppZapper-3000-caliber blue macOS Finder folder with beveled tab & micro-label.
    private func drawFinderFolder(
        in gc: inout GraphicsContext,
        at pt: CGPoint,
        scale: CGFloat,
        rotation: Angle,
        alpha: Double,
        label: String
    ) {
        gc.drawLayer { ctx in
            ctx.translateBy(x: pt.x, y: pt.y)
            ctx.rotate(by: rotation)
            ctx.scaleBy(x: scale, y: scale)
            ctx.opacity = alpha

            let tab = Path(roundedRect: CGRect(x: -16, y: -14, width: 13, height: 6.5), cornerRadius: 2.2)
            let body = Path(roundedRect: CGRect(x: -16, y: -9.5, width: 32, height: 22), cornerRadius: 3.6)

            ctx.fill(tab, with: .color(Color(red: 0.28, green: 0.68, blue: 0.98)))
            ctx.stroke(tab, with: .color(Color(red: 0.04, green: 0.10, blue: 0.22)), lineWidth: 1.8)

            ctx.fill(
                body,
                with: .linearGradient(
                    Gradient(colors: [
                        Color(red: 0.56, green: 0.84, blue: 1.0),
                        Color(red: 0.22, green: 0.62, blue: 0.98)
                    ]),
                    startPoint: CGPoint(x: 0, y: -9.5),
                    endPoint: CGPoint(x: 0, y: 12.5)
                )
            )
            ctx.stroke(body, with: .color(Color(red: 0.04, green: 0.10, blue: 0.22)), lineWidth: 1.8)

            // RFO2 — Gloss top stripe
            ctx.fill(
                Path(roundedRect: CGRect(x: -13.5, y: -7.2, width: 27, height: 2.5), cornerRadius: 1.2),
                with: .color(Color.white.opacity(0.45))
            )

            let caption = Text(label)
                .font(.system(size: 6.8, weight: .heavy, design: .rounded))
                .foregroundColor(Color(red: 0.03, green: 0.14, blue: 0.30))
            ctx.draw(ctx.resolve(caption), at: CGPoint(x: 0, y: 4.5), anchor: .center)
        }
    }

    // RFO2 — Crisp white dog-eared macOS .plist / .bom document page with ink outline.
    private func drawPlistSheet(
        in gc: inout GraphicsContext,
        at pt: CGPoint,
        scale: CGFloat,
        rotation: Angle,
        alpha: Double,
        tag: String
    ) {
        gc.drawLayer { ctx in
            ctx.translateBy(x: pt.x, y: pt.y)
            ctx.rotate(by: rotation)
            ctx.scaleBy(x: scale, y: scale)
            ctx.opacity = alpha

            var page = Path()
            page.move(to: CGPoint(x: -11, y: -14))
            page.addLine(to: CGPoint(x: 4, y: -14))
            page.addLine(to: CGPoint(x: 11, y: -7))
            page.addLine(to: CGPoint(x: 11, y: 14))
            page.addLine(to: CGPoint(x: -11, y: 14))
            page.closeSubpath()

            ctx.fill(page, with: .color(Color(red: 0.97, green: 0.985, blue: 1.0)))
            ctx.stroke(page, with: .color(Color(red: 0.05, green: 0.10, blue: 0.20)), lineWidth: 1.8)

            var fold = Path()
            fold.move(to: CGPoint(x: 4, y: -14))
            fold.addLine(to: CGPoint(x: 4, y: -7))
            fold.addLine(to: CGPoint(x: 11, y: -7))
            fold.closeSubpath()
            ctx.fill(fold, with: .color(Color(red: 0.78, green: 0.84, blue: 0.92)))
            ctx.stroke(fold, with: .color(Color(red: 0.05, green: 0.10, blue: 0.20)), lineWidth: 1.4)

            ctx.fill(Path(roundedRect: CGRect(x: -7, y: -4.5, width: 13, height: 2), cornerRadius: 1), with: .color(Color(red: 0.45, green: 0.54, blue: 0.66)))
            ctx.fill(Path(roundedRect: CGRect(x: -7, y: -0.5, width: 10, height: 2), cornerRadius: 1), with: .color(Color(red: 0.55, green: 0.64, blue: 0.76)))

            let text = Text(tag)
                .font(.system(size: 6.2, weight: .black, design: .monospaced))
                .foregroundColor(Color(red: 0.06, green: 0.52, blue: 0.92))
            ctx.draw(ctx.resolve(text), at: CGPoint(x: 0, y: 8.5), anchor: .center)
        }
    }

    // RFO2 — Draws the real target application icon with a glowing arcade aura.
    private func drawTargetAppToken(
        in gc: inout GraphicsContext,
        icon: NSImage,
        at pt: CGPoint,
        scale: CGFloat,
        rotation: Angle,
        alpha: Double,
        haloColor: Color
    ) {
        let resolved = gc.resolve(Image(nsImage: icon))
        gc.drawLayer { ctx in
            ctx.translateBy(x: pt.x, y: pt.y)
            ctx.rotate(by: rotation)
            ctx.scaleBy(x: scale, y: scale)
            ctx.opacity = alpha
            if haloColor != .clear {
                ctx.fill(
                    Path(ellipseIn: CGRect(x: -14, y: -14, width: 28, height: 28)),
                    with: .color(haloColor.opacity(0.30))
                )
            }
            ctx.draw(resolved, in: CGRect(x: -11, y: -11, width: 22, height: 22))
        }
    }

    // MARK: - Volumetric Cartoon Smoke, Sparks, Star Glints & Arcade Popups

    private func drawStarGlint(in gc: inout GraphicsContext, at pt: CGPoint, radius: CGFloat, color: Color) {
        var star = Path()
        let inner = radius * 0.24
        for i in 0..<8 {
            let a = Double(i) * (.pi / 4.0)
            let r = (i % 2 == 0) ? radius : inner
            let p = CGPoint(x: pt.x + CGFloat(cos(a)) * r, y: pt.y + CGFloat(sin(a)) * r)
            if i == 0 { star.move(to: p) } else { star.addLine(to: p) }
        }
        star.closeSubpath()
        gc.fill(star, with: .color(color))
    }

    // RFO2 — Stylized AppZapper-inspired billowing cartoon smoke/dust puffs drifting upward on chomps & sprints.
    private func drawSmokePuffs(
        in gc: inout GraphicsContext,
        origin: CGPoint,
        seed: Int,
        t: Double,
        tint: Color,
        count: Int
    ) {
        let eased = 1.0 - pow(1.0 - t, 2.4)
        let alpha = max(0, 1.0 - t)
        for i in 0..<count {
            let angle = -Double.pi * 0.92 + Double(i) * (Double.pi * 0.84 / Double(max(1, count - 1))) + sin(Double(seed + i)) * 0.18
            let dist = (18.0 + Double((i * 11 + seed) % 5) * 8.0) * eased
            let px = origin.x + CGFloat(cos(angle) * dist * 1.25)
            let py = origin.y + CGFloat(sin(angle) * dist - 18.0 * eased)
            let r = CGFloat((7.0 + Double(i % 3) * 3.5) * (0.55 + 0.95 * eased))
            let puffRect = CGRect(x: px - r, y: py - r, width: r * 2, height: r * 2)
            gc.fill(Path(ellipseIn: puffRect), with: .color(tint.opacity(0.65 * alpha)))
            gc.stroke(Path(ellipseIn: puffRect), with: .color(Color.white.opacity(0.32 * alpha)), lineWidth: 1)
        }
    }

    private func drawChompSparksAndCrumbs(
        in gc: inout GraphicsContext,
        origin: CGPoint,
        seed: Int,
        t: Double,
        accent: Color,
        accent2: Color
    ) {
        let eased = 1.0 - pow(1.0 - t, 3)
        let alpha = max(0, 1.0 - t)

        // RFO2 — Crisp expanding chomp shock ring
        let ringR = CGFloat(14 + 38 * eased)
        gc.stroke(
            Path(ellipseIn: CGRect(x: origin.x - ringR, y: origin.y - ringR * 0.62, width: ringR * 2, height: ringR * 1.24)),
            with: .color(accent2.opacity(0.55 * alpha)),
            lineWidth: CGFloat(2.8 * (1 - t))
        )

        // RFO2 — Electric cyan & amber lightning sparks + tumbling paper scraps
        for i in 0..<12 {
            let angle = Double(i) * (.pi * 2.0 / 12.0) + Double(seed) * 0.43
            let dist = (20.0 + Double((i * 13 + seed) % 5) * 9.0) * eased
            let px = origin.x + CGFloat(cos(angle) * dist * 1.18)
            let py = origin.y + CGFloat(sin(angle) * dist * 0.78 + t * t * 18.0)

            if i % 3 == 0 {
                // RFO2 — Crisp tumbling mini paper/folder crumb
                gc.drawLayer { ctx in
                    ctx.translateBy(x: px, y: py)
                    ctx.rotate(by: Angle.degrees(Double(i * 45) + t * 240))
                    let crumb = Path(roundedRect: CGRect(x: -3.5, y: -2.5, width: 7, height: 5), cornerRadius: 1)
                    ctx.fill(crumb, with: .color((i % 2 == 0 ? Color.white : Color(red: 0.45, green: 0.82, blue: 1.0)).opacity(0.92 * alpha)))
                }
            } else {
                // RFO2 — Radiant arcade spark orb
                let r = CGFloat((4.0 - 2.4 * t) * (i % 2 == 0 ? 1.15 : 0.85))
                let sparkColor = (i % 2 == 0) ? Color(red: 0.24, green: 0.90, blue: 1.0) : accent2
                gc.fill(
                    Path(ellipseIn: CGRect(x: px - r, y: py - r, width: r * 2, height: r * 2)),
                    with: .color(sparkColor.opacity(0.95 * alpha))
                )
            }
        }
    }

    private func drawArcadePopup(
        in gc: inout GraphicsContext,
        origin: CGPoint,
        seed: Int,
        t: Double,
        words: [String],
        accent: Color,
        accent2: Color
    ) {
        let label = words[((seed % words.count) + words.count) % words.count]
        let rise = CGFloat(12 + 28 * (1 - pow(1 - t, 2)))
        let alpha = t < 0.20 ? (t / 0.20) : max(0, 1 - (t - 0.20) / 0.80)
        let popPoint = CGPoint(x: origin.x + CGFloat(seed % 2 == 0 ? 14 : -14), y: origin.y - rise)

        let shadowText = Text(label)
            .font(.system(size: 13, weight: .black, design: .rounded))
            .foregroundColor(Color(red: 0.04, green: 0.08, blue: 0.16))
        let fillText = Text(label)
            .font(.system(size: 13, weight: .black, design: .rounded))
            .foregroundColor(seed % 2 == 0 ? accent : accent2)

        gc.drawLayer { ctx in
            ctx.opacity = alpha
            ctx.draw(ctx.resolve(shadowText), at: CGPoint(x: popPoint.x, y: popPoint.y + 1.5), anchor: .center)
            ctx.draw(ctx.resolve(fillText), at: popPoint, anchor: .center)
        }
    }

    private func drawVictoryConfetti(in gc: inout GraphicsContext, center: CGPoint, vAge: TimeInterval) {
        let waveT = min(1.0, vAge / 0.65)
        let waveR = CGFloat(24 + 195 * (1 - pow(1 - waveT, 3)))
        gc.stroke(
            Path(ellipseIn: CGRect(x: center.x - waveR, y: center.y - waveR * 0.62, width: waveR * 2, height: waveR * 1.24)),
            with: .color(ChuckItPalette.successGreen.opacity(0.68 * (1 - waveT))),
            lineWidth: CGFloat(4.5 * (1 - waveT))
        )

        let palette: [Color] = [
            Color(red: 0.14, green: 0.90, blue: 0.50),
            Color(red: 0.36, green: 0.98, blue: 0.66),
            Color(red: 1.0, green: 0.82, blue: 0.18),
            Color(red: 0.24, green: 0.78, blue: 1.0),
            Color.white
        ]

        for i in 0..<30 {
            let angle = Double(i) * (2.0 * .pi / 30.0) + sin(Double(i) * 1.7) * 0.14
            let speed = 140.0 + Double((i * 19) % 7) * 26.0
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
        let t = min(1.0, age / 0.42)
        if t < 1.0 {
            let inv = 1.0 - t
            return CGFloat(1.0 + 0.18 * exp(-4.8 * t) * sin(t * 11.5) - 0.58 * inv * inv * inv)
        }
        return CGFloat(1.0 + 0.015 * sin(age * 6.0))
    }

    var body: some View {
        ZStack {
            Canvas { gc, size in
                let c = CGPoint(x: size.width * 0.5, y: size.height * 0.48)
                let rayCount = 12
                let spin = age * 0.65
                for i in 0..<rayCount {
                    let a0 = spin + Double(i) * (2.0 * .pi / Double(rayCount))
                    let a1 = a0 + 0.16
                    var ray = Path()
                    ray.move(to: c)
                    ray.addLine(to: CGPoint(x: c.x + CGFloat(cos(a0) * 160), y: c.y + CGFloat(sin(a0) * 96)))
                    ray.addLine(to: CGPoint(x: c.x + CGFloat(cos(a1) * 160), y: c.y + CGFloat(sin(a1) * 96)))
                    ray.closeSubpath()
                    gc.fill(ray, with: .color(Color(red: 0.16, green: 0.92, blue: 0.48).opacity(0.20)))
                }
            }
            .frame(width: 360, height: 150)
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
                        // RFO2 — Recessed armored game-HUD track
                        barShape
                            .fill(Color(red: 0.075, green: 0.095, blue: 0.145))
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
                                    .opacity(isVictory ? 0.45 : (0.16 + 0.08 * pulse)),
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

                        // RFO2 — Liquid multi-stop health charge fill
                        if fillWidth > 0 {
                            barShape
                                .fill(fillGradient(for: clamped))
                                .frame(width: fillWidth, height: h - 4)
                                .padding(.leading, 2)
                                .overlay(alignment: .top) {
                                    // RFO2 — Glossy arcade candy-glass top highlight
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
                                    // RFO2 — 120Hz diagonal energy shimmer sweeping through the bar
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
                                    // RFO2 — White-hot arcade charge edge tip while filling
                                    if clamped > 0.03 && clamped < 0.995 {
                                        Capsule()
                                            .fill(Color.white.opacity(0.88))
                                            .frame(width: 4, height: h - 8)
                                            .blur(radius: 1.2)
                                            .padding(.trailing, 2)
                                    }
                                }
                        }

                        // RFO2 — Subtle 10-segment video-game HP bar tick notches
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
        .frame(maxWidth: 388)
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
                    Color(red: 0.88, green: 0.16, blue: 0.22),
                    Color(red: 1.0, green: 0.46, blue: 0.14),
                    Color(red: 1.0, green: 0.80, blue: 0.16)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
    }
}
