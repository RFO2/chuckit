// RFO2 — ChuckCanMotion.swift
// RFO2 — Motion for the ChuckCan artwork: a lid split from the same image, shared
// RFO2 — spring timings, the lid sound, haptics, dust puffs and the rolling total.
// RFO2 — Pure presentation. No colors, fonts or layout styling are introduced here.

import AppKit
import SwiftUI

/// RFO2 — One vocabulary of springs so every screen moves with the same physics.
enum ChuckMotion {
    static let lidOpen = Animation.spring(duration: 0.30, bounce: 0.18)
    static let lidSnap = Animation.spring(duration: 0.38, bounce: 0.42)
    static let hover = Animation.spring(duration: 0.34, bounce: 0.22)
    static let fall = Animation.spring(duration: 0.42, bounce: 0.0)
    static let screen = Animation.spring(duration: 0.42, bounce: 0.0)
    static let roll = Animation.spring(duration: 1.0, bounce: 0.0)
    static let fade = Animation.spring(duration: 0.25, bounce: 0.0)

    static let soundDefaultsKey = "lidSoundEnabled"
    static let quickChuckDefaultsKey = "quickChuckEnabled"

    /// RFO2 — A soft system thunk on lid close, quiet and optional.
    static func thunk() {
        let enabled = UserDefaults.standard.object(forKey: soundDefaultsKey) as? Bool ?? true
        guard enabled, let sound = NSSound(named: "Pop")?.copy() as? NSSound else { return }
        sound.volume = 0.22
        sound.play()
    }

    /// RFO2 — Crisp completion chime when items land cleanly in Trash.
    static func chime() {
        let enabled = UserDefaults.standard.object(forKey: soundDefaultsKey) as? Bool ?? true
        guard enabled, let sound = NSSound(named: "Glass")?.copy() as? NSSound else { return }
        sound.volume = 0.28
        sound.play()
    }

    /// RFO2 — Soft binocular radar lock ping when Detective Chuck spots a hidden file pile.
    static func spotPing() {
        let enabled = UserDefaults.standard.object(forKey: soundDefaultsKey) as? Bool ?? true
        guard enabled, let sound = NSSound(named: "Tink")?.copy() as? NSSound else { return }
        sound.volume = 0.14
        sound.play()
    }

    /// RFO2 — Playful crisp chomp accent when App Muncher Chuck snaps shut on a bite of files.
    static func chompSnap() {
        let enabled = UserDefaults.standard.object(forKey: soundDefaultsKey) as? Bool ?? true
        guard enabled, let sound = (NSSound(named: "Pop") ?? NSSound(named: "Bottle"))?.copy() as? NSSound else { return }
        sound.volume = 0.22
        sound.play()
    }

    /// RFO2 — Celebratory arcade fanfare ping for scan-locked and clean-sweep victory banners.
    static func victoryFanfare() {
        let enabled = UserDefaults.standard.object(forKey: soundDefaultsKey) as? Bool ?? true
        guard enabled else { return }
        let sound = (NSSound(named: "Hero") ?? NSSound(named: "Glass"))?.copy() as? NSSound
        sound?.volume = 0.30
        sound?.play()
    }

    /// RFO2 — Trackpad tap where supported; silently nothing elsewhere.
    static func tap() {
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
    }

    /// RFO2 — Stronger alignment tap when Chuck locks onto victory or snaps shut.
    static func victoryTap() {
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }
}

/// RFO2 — The ChuckCan image drawn as a body plus a hinged lid cut from the same art,
/// RFO2 — so it stays pixel-identical at rest. lidOpen 0...1, tilt in degrees, directional
/// RFO2 — lidOpensRight hinge, plus 120Hz squash-and-stretch and 3D yaw for omnidirectional gobbling.
struct ChuckCanFigure: View {
    var width: CGFloat
    var lidOpen: Double = 0
    var tilt: Double = 0
    var squashX: CGFloat = 1
    var squashY: CGFloat = 1
    var yaw: Double = 0
    var lidOpensRight: Bool = false
    var suctionGlow: Color = .clear

    /// RFO2 — Fraction of the artwork height occupied by the lid and rim.
    private let lidFraction: CGFloat = 0.345
    private var height: CGFloat { width * 534 / 400 }

    var body: some View {
        let hingeAnchor = UnitPoint(x: lidOpensRight ? 0.07 : 0.93, y: lidFraction)
        let lidAngle = (lidOpensRight ? 42.0 : -42.0) * lidOpen

        ZStack(alignment: .top) {
            // RFO2 — Subtle glowing inner chute cavity revealed as Chuck's hinged lid snaps open.
            if lidOpen > 0.12 {
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                suctionGlow.opacity(0.45 * lidOpen),
                                Color.black.opacity(0.55 * lidOpen),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 2,
                            endRadius: width * 0.36
                        )
                    )
                    .frame(width: width * 0.62, height: height * 0.15)
                    .offset(y: height * (lidFraction - 0.05))
            }

            art
                .mask(alignment: .bottom) {
                    Rectangle().frame(height: height * (1 - lidFraction) + 1)
                }
            art
                .mask(alignment: .top) {
                    Rectangle().frame(height: height * lidFraction)
                }
                // RFO2 — The shadow deepens as the lid lifts away from the rim.
                .shadow(color: .black.opacity(0.26 * lidOpen), radius: 7 * lidOpen, y: 3.5 * lidOpen)
                .rotationEffect(.degrees(lidAngle), anchor: hingeAnchor)
                .offset(y: -5.5 * lidOpen)
        }
        .frame(width: width, height: height)
        .compositingGroup()
        .scaleEffect(x: squashX, y: squashY, anchor: .bottom)
        .rotationEffect(.degrees(tilt), anchor: .bottom)
        .rotation3DEffect(.degrees(yaw), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
        .accessibilityHidden(true)
    }

    private var art: some View {
        Image("ChuckCan")
            .resizable()
            .interpolation(.high)
            .antialiased(true)
            .scaledToFit()
            .frame(width: width, height: height)
    }
}

/// RFO2 — A few soft puffs that drift up and out of the can's mouth, then vanish.
struct DustPuffs: View {
    var trigger: Int
    @State private var spread = false
    @State private var visible = false
    private let puffs: [(x: CGFloat, y: CGFloat, size: CGFloat)] = [
        (-26, -14, 10), (-12, -24, 8), (2, -28, 11), (16, -22, 8), (28, -12, 9)
    ]

    var body: some View {
        ZStack {
            ForEach(puffs.indices, id: \.self) { i in
                let p = puffs[i]
                Circle()
                    .fill(Color.secondary.opacity(0.28))
                    .frame(width: p.size, height: p.size)
                    .blur(radius: spread ? 2.5 : 0.5)
                    .scaleEffect(spread ? 1.5 : 0.4)
                    .offset(x: spread ? p.x : p.x * 0.2, y: spread ? p.y : 0)
                    .opacity(visible ? (spread ? 0 : 1) : 0)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) {
            spread = false
            visible = true
            withAnimation(.spring(duration: 0.7, bounce: 0)) { spread = true }
        }
    }
}

/// RFO2 — Canonical App Muncher cute monster trashcan pose vocabulary backed by halo-free 512px RGBA sprites.
enum ChuckMonsterPose: String {
    case idle = "ChuckMunchIdle"
    case lookHighRight = "ChuckMunchLookHighRight"
    case lookHighLeft = "ChuckMunchLookHighLeft"
    case lookLowRight = "ChuckMunchLookLowRight"
    case lookLowLeft = "ChuckMunchLookLowLeft"
    case scout = "ChuckMunchScout"
    case grabRight = "ChuckMunchGrab"
    case grabLeft = "ChuckMunchGrabLeft"
    case gobbleOpen = "ChuckMunchOpen"
    case gobbleChomp = "ChuckMunchChomp"
    case victory = "ChuckMunchVictory"
}

/// RFO2 — Analytic 120Hz pose snapshot for Chuck's hand-over-eyes side-to-side, high-and-low lookout sweep.
struct ChuckLookoutFrame {
    var pose: ChuckMonsterPose
    var offsetX: CGFloat
    var offsetY: CGFloat
    var tilt: Double
    var yaw: Double
    var pitch: Double
    var squashX: CGFloat
    var squashY: CGFloat

    /// RFO2 — Evaluates a continuous 120Hz explorer lookout cycle (High-Left -> High-Right -> Low-Right -> Low-Left -> Center).
    static func evaluate(elapsed: TimeInterval) -> ChuckLookoutFrame {
        struct Keyframe {
            let pose: ChuckMonsterPose
            let x: Double
            let y: Double
            let tilt: Double
            let yaw: Double
            let pitch: Double
            let sx: Double
            let sy: Double
            let swayX: Double
            let swayYaw: Double
        }

        // RFO2 — Five expressive stops with distinct standing-tall high gazes, crouched low gazes, and a quick eager center glance.
        let stops: [Keyframe] = [
            Keyframe(pose: .lookHighLeft,  x: -12, y: -3.0, tilt: -4.5, yaw: -16, pitch: -8.5, sx: 0.99, sy: 1.02, swayX: -3.5, swayYaw: -4.5),
            Keyframe(pose: .lookHighRight, x:  12, y: -3.0, tilt:  4.8, yaw:  16, pitch: -8.5, sx: 0.99, sy: 1.02, swayX:  3.5, swayYaw:  4.5),
            Keyframe(pose: .lookLowRight,  x:  14, y:  3.5, tilt:  6.5, yaw:  15, pitch:  8.0, sx: 1.04, sy: 0.96, swayX:  3.5, swayYaw:  4.0),
            Keyframe(pose: .lookLowLeft,   x: -14, y:  3.5, tilt: -6.5, yaw: -15, pitch:  8.0, sx: 1.04, sy: 0.96, swayX: -3.5, swayYaw: -4.0),
            Keyframe(pose: .idle,          x:   0, y: -1.0, tilt:  0.0, yaw:   0, pitch:  0.0, sx: 1.00, sy: 1.00, swayX:  0.0, swayYaw:  0.0)
        ]

        // RFO2 — Unequal beat weights give each hand-over-eyes scan 1.45s to read clearly and 0.85s for the friendly center glance.
        let weights: [Double] = [1.45, 1.45, 1.45, 1.45, 0.85]
        let total = weights.reduce(0, +)
        var t = elapsed.truncatingRemainder(dividingBy: total)
        if t < 0 { t += total }

        var idx = 0
        for i in 0..<weights.count {
            if t < weights[i] || i == weights.count - 1 {
                idx = i
                break
            }
            t -= weights[i]
        }

        let segFrac = max(0, min(1, t / weights[idx]))
        let prev = stops[(idx - 1 + stops.count) % stops.count]
        let curr = stops[idx]

        // RFO2 — Smooth quintic transition over the first 28% of each beat, then an alive inquisitive hold-sway.
        let transitionSpan = 0.28
        let blend: Double
        if segFrac < transitionSpan {
            let u = segFrac / transitionSpan
            blend = u * u * u * (u * (u * 6 - 15) + 10)
        } else {
            blend = 1.0
        }

        let holdFrac = segFrac > transitionSpan ? (segFrac - transitionSpan) / (1.0 - transitionSpan) : 0.0
        let holdWave = sin(holdFrac * .pi)
        let breath = sin(elapsed * 2.8)

        // RFO2 — Elastic micro-hop & squash pulse centered on the sprite handoff so turns feel silky and hand-animated at 120Hz.
        let turnImpulse = segFrac < transitionSpan ? sin((segFrac / transitionSpan) * .pi) : 0.0
        let hopY = -4.2 * turnImpulse - (curr.pose == .idle ? 3.5 * sin(holdFrac * .pi) : 0.0)
        let pulseSX = 0.035 * turnImpulse
        let pulseSY = -0.030 * turnImpulse

        let x = prev.x + (curr.x - prev.x) * blend + curr.swayX * holdWave
        let y = prev.y + (curr.y - prev.y) * blend + hopY - breath * 1.4
        let tilt = prev.tilt + (curr.tilt - prev.tilt) * blend + breath * 1.1
        let yaw = prev.yaw + (curr.yaw - prev.yaw) * blend + curr.swayYaw * holdWave
        let pitch = prev.pitch + (curr.pitch - prev.pitch) * blend
        let sx = prev.sx + (curr.sx - prev.sx) * blend + pulseSX - breath * 0.010
        let sy = prev.sy + (curr.sy - prev.sy) * blend + pulseSY + breath * 0.012

        // RFO2 — Swap sprite right at the midpoint of the turn sweep so direction changes match body yaw seamlessly.
        let activePose = segFrac < (transitionSpan * 0.48) ? prev.pose : curr.pose

        return ChuckLookoutFrame(
            pose: activePose,
            offsetX: CGFloat(x),
            offsetY: CGFloat(y),
            tilt: tilt,
            yaw: yaw,
            pitch: pitch,
            squashX: CGFloat(sx),
            squashY: CGFloat(sy)
        )
    }
}

/// RFO2 — Renders the App Muncher monster character with true 120Hz ProMotion squash-and-stretch,
/// RFO2 — velocity lean, 3D yaw & pitch, directional facing, and optional mouth/rim glow without raster jitter.
struct ChuckMonsterFigure: View {
    var pose: ChuckMonsterPose
    var size: CGFloat = 136
    var facingLeft: Bool = false
    var tilt: Double = 0
    var yaw: Double = 0
    var pitch: Double = 0
    var squashX: CGFloat = 1
    var squashY: CGFloat = 1
    var mouthGlow: Color = .clear
    var mouthGlowStrength: Double = 0

    var body: some View {
        ZStack {
            // RFO2 — Warm inner hunger aura radiating gently behind Chuck's wide-open toothed jaw.
            if mouthGlowStrength > 0.02 {
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                mouthGlow.opacity(0.42 * mouthGlowStrength),
                                mouthGlow.opacity(0.10 * mouthGlowStrength),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 4,
                            endRadius: size * 0.44
                        )
                    )
                    .frame(width: size * 0.78, height: size * 0.44)
                    .offset(y: -size * 0.14)
                    .blur(radius: 6)
            }

            Image(pose.rawValue)
                .resizable()
                .interpolation(.high)
                .antialiased(true)
                .scaledToFit()
                .frame(width: size, height: size)
                .scaleEffect(x: facingLeft ? -1 : 1, y: 1)
        }
        .frame(width: size, height: size)
        .compositingGroup()
        .scaleEffect(x: squashX, y: squashY, anchor: .bottom)
        .rotationEffect(.degrees(tilt), anchor: .bottom)
        .rotation3DEffect(.degrees(pitch), axis: (x: 1, y: 0, z: 0), perspective: 0.45)
        .rotation3DEffect(.degrees(yaw), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
        .accessibilityHidden(true)
    }
}

/// RFO2 — An app icon that floats over the can during a drop or an undo.
struct FlyingAppIcon: View {
    let image: NSImage
    var body: some View {
        Image(nsImage: image)
            .resizable()
            .interpolation(.high)
            .frame(width: 64, height: 64)
            .shadow(color: .black.opacity(0.18), radius: 4, y: 2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
