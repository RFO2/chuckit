// RFO2 — DeletionConfirmationSheet.swift
// RFO2 — Requires a fresh review acknowledgment for each removal attempt.
// RFO2 — The sheet sends a callback only after acknowledgment and a nonempty selection.
// RFO2 — It owns no filesystem operation and never stores consent as a preference.
// RFO2 — See DEVELOPMENT.md for the full workflow and file map.

import AppKit
import SwiftUI

struct DeletionConfirmationSheet: View {
    let appName: String
    var appURL: URL? = nil
    let itemCount: Int
    var totalBytes: Int64 = 0
    var onCancel: () -> Void
    var onDelete: () -> Void

    // RFO2 — Use transient State and reset it on appearance. An acknowledgment from a
    // RFO2 — previous operation cannot authorize this selection.
    @State private var reviewedItems = false
    private var itemDescription: String { itemCount == 1 ? "item" : "items" }

    var body: some View {
        VStack(alignment: .leading, spacing: ChuckSpace.m) {
            // Hero header
            HStack(spacing: 14) {
                if let appURL {
                    Image(nsImage: BundleInspector.icon(for: appURL))
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 44, height: 44)
                        .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
                } else {
                    Image(systemName: "trash.circle.fill")
                        .font(.system(size: 38))
                        .foregroundColor(ChuckItPalette.brandRed)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("Move \(appName) to Trash?")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundColor(ChuckItPalette.inkPrimary)
                    HStack(spacing: 6) {
                        ChuckBadge(
                            text: "\(itemCount) \(itemDescription)",
                            tint: ChuckItPalette.brandRed,
                            background: ChuckItPalette.brandRedSoft
                        )
                        if totalBytes > 0 {
                            ChuckBadge(
                                text: ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file),
                                tint: ChuckItPalette.inkSecondary,
                                background: ChuckItPalette.surfaceMuted
                            )
                        }
                    }
                }
            }

            // Safety callout card
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 14))
                    .foregroundColor(ChuckItPalette.warningAmber)
                    .padding(.top, 2)
                Text(DeletionNotice.instructions)
                    .font(.callout)
                    .foregroundColor(ChuckItPalette.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(2)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ChuckItPalette.warningAmberSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(ChuckItPalette.warningAmber.opacity(0.22), lineWidth: 1)
            }

            // Required per-attempt acknowledgment
            VStack(alignment: .leading, spacing: 8) {
                Toggle("I have reviewed every selected item and unchecked anything I want to keep.", isOn: $reviewedItems)
                    .toggleStyle(.checkbox)
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(ChuckItPalette.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    Image(systemName: "arrow.uturn.backward.circle.fill")
                        .font(.caption)
                        .foregroundColor(ChuckItPalette.successGreen)
                    Text("Items remain recoverable in macOS Trash. AppMuncher never empties Trash.")
                        .font(.caption)
                        .foregroundColor(ChuckItPalette.inkSecondary)
                }
            }
            .glassCard(padding: 14)

            // Action buttons
            HStack {
                Button("Cancel", role: .cancel, action: onCancel)
                    .buttonStyle(ChuckPillButtonStyle(variant: .secondaryWhite, compact: true))
                    .keyboardShortcut(.cancelAction)
                Spacer()
                // RFO2 — Check the acknowledgment inside the action as well as disabling the button.
                Button {
                    guard reviewedItems, itemCount > 0 else { return }
                    onDelete()
                } label: {
                    Label("Move \(itemCount) \(itemDescription) to Trash", systemImage: "trash.fill")
                }
                .buttonStyle(ChuckPillButtonStyle(variant: .primaryRed, compact: true))
                .disabled(!reviewedItems || itemCount == 0)
            }
            .padding(.top, 2)
        }
        .padding(ChuckSpace.l)
        .frame(width: 480)
        .background(ChuckItPalette.surround)
        .preferredColorScheme(ChuckTheme.current.colorScheme)
        .onAppear { reviewedItems = false }
    }
}
