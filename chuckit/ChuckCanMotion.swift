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

    /// RFO2 — Cookie-Monster "OM NOM!" + crispy cookie crunch when an app drops into AppMuncher's jaw.
    static func dropMunch() {
        let enabled = UserDefaults.standard.object(forKey: soundDefaultsKey) as? Bool ?? true
        guard enabled else { return }
        if !MunchSoundPlayer.play(named: "munch_drop", volume: 0.72) {
            thunk()
        }
    }

    /// RFO2 — Cookie-Monster "OM NOM NOM!" + crispy cookie crunching synced to each gobble beat.
    static func chompSnap(beat: Int = 0) {
        let enabled = UserDefaults.standard.object(forKey: soundDefaultsKey) as? Bool ?? true
        guard enabled else { return }
        let clips = ["munch_nom_1", "munch_nom_2", "munch_nom_3"]
        let clip = clips[((beat % clips.count) + clips.count) % clips.count]
        if !MunchSoundPlayer.play(named: clip, volume: 0.70) {
            guard let sound = (NSSound(named: "Pop") ?? NSSound(named: "Bottle"))?.copy() as? NSSound else { return }
            sound.volume = 0.22
            sound.play()
        }
    }

    /// RFO2 — Satisfied final crunch + gravelly "Mmm, YUM!" + sparkle chime on clean deletion victory.
    static func munchVictory() {
        let enabled = UserDefaults.standard.object(forKey: soundDefaultsKey) as? Bool ?? true
        guard enabled else { return }
        if !MunchSoundPlayer.play(named: "munch_victory", volume: 0.76) {
            victoryFanfare()
        }
    }

    /// RFO2 — Celebratory arcade fanfare ping for scan-locked victory banners.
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

/// RFO2 — Retains active polyphonic bundled WAV clips so overlapping Cookie-Monster chomps never clip or deallocate early.
private enum MunchSoundPlayer {
    @MainActor private static var templates: [String: NSSound] = [:]
    @MainActor private static var active: [NSSound] = []

    @discardableResult
    static func play(named name: String, volume: Float) -> Bool {
        guard let url = Bundle.main.url(forResource: name, withExtension: "wav", subdirectory: "Sounds")
            ?? Bundle.main.url(forResource: name, withExtension: "wav") else {
            return false
        }
        DispatchQueue.main.async {
            active.removeAll { !$0.isPlaying }
            let base: NSSound
            if let cached = templates[name] {
                base = cached
            } else if let loaded = NSSound(contentsOf: url, byReference: true) {
                templates[name] = loaded
                base = loaded
            } else {
                return
            }
            guard let instance = base.copy() as? NSSound else { return }
            instance.volume = volume
            active.append(instance)
            instance.play()
        }
        return true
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

/// RFO2 — Analytic pose snapshot for Chuck's crisp, planted hand-over-head bulging-eye lookout cycle.
struct ChuckLookoutFrame {
    var pose: ChuckMonsterPose
    var offsetX: CGFloat
    var offsetY: CGFloat
    var tilt: Double
    var yaw: Double
    var pitch: Double
    var squashX: CGFloat
    var squashY: CGFloat

    /// RFO2 — Classic cartoon pose-to-pose lookout timing: snappy 0.14s single-pop entry followed by
    /// RFO2 — a completely rock-steady planted hold (zero continuous sine wobble, zero 3D skewing).
    static func evaluate(elapsed: TimeInterval) -> ChuckLookoutFrame {
        // RFO2 — Idle (normal eyes) -> High-Left -> High-Right -> crouched Low-Right -> crouched Low-Left (big bulging eyes).
        let stops: [(pose: ChuckMonsterPose, duration: Double, popStyle: Int)] = [
            (.idle,          1.15, 0),
            (.lookHighLeft,  1.45, 1),
            (.lookHighRight, 1.45, 1),
            (.lookLowRight,  1.45, 2),
            (.lookLowLeft,   1.45, 2)
        ]

        let total = stops.reduce(0.0) { $0 + $1.duration }
        var local = elapsed.truncatingRemainder(dividingBy: total)
        if local < 0 { local += total }

        var chosen = stops[0]
        for stop in stops {
            if local < stop.duration {
                chosen = stop
                break
            }
            local -= stop.duration
        }

        // RFO2 — Single crisp 0.14s cartoon pop settle right as Chuck snaps into a pose, then 100% still hold!
        let popWindow = 0.14
        let pop = local < popWindow ? sin((local / popWindow) * .pi) : 0.0

        let offsetY: Double
        let sx: Double
        let sy: Double
        switch chosen.popStyle {
        case 1:
            // RFO2 — Crisp upward eye-bulge pop as Chuck throws his hand up over his brow looking high.
            offsetY = -3.0 * pop
            sx = 1.0 - 0.032 * pop
            sy = 1.0 + 0.048 * pop
        case 2:
            // RFO2 — Crisp grounded crouch settle as Chuck bends his knees peering low.
            offsetY = 2.0 * pop
            sx = 1.0 + 0.045 * pop
            sy = 1.0 - 0.040 * pop
        default:
            // RFO2 — Subtle relaxed settle returning to calm idle stance.
            offsetY = 0.0
            sx = 1.0 + 0.022 * pop
            sy = 1.0 - 0.022 * pop
        }

        return ChuckLookoutFrame(
            pose: chosen.pose,
            offsetX: 0,
            offsetY: CGFloat(offsetY),
            tilt: 0,
            yaw: 0,
            pitch: 0,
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
