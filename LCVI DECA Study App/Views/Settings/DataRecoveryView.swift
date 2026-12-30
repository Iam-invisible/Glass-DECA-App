//
//  DataRecoveryView.swift
//  LCVI DECA Study App
//
//  A visible, exportable recovery surface for a store that could not open.
//

import SwiftUI

struct DataRecoveryView: View {
    let info: PersistenceRecoveryInfo
    var showsDoneButton = false
    /// Deletes the preserved files. Settings passes it; the sheet shown at
    /// launch, straight after the failure, does not, so the only copy of the
    /// old data cannot be thrown away in the same moment it was saved.
    var onDelete: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var confirmingDelete = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Metrics.tileGap) {
                VStack(alignment: .leading, spacing: 12) {
                    IconWell(symbol: "externaldrive.badge.exclamationmark")
                    Text("Your previous data was preserved")
                        .font(.appTitle)
                        .foregroundStyle(Palette.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text("Glass could not open the previous study database, so it preserved the original files in a recovery folder before starting a new local database. Nothing in that failed store was discarded.")
                        .font(.appCallout)
                        .foregroundStyle(Palette.textSecondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .appCard(padding: 20)

                PageSection(title: "Recovery details") {
                    recoveryRow("Created", info.createdAt.formatted(date: .abbreviated, time: .shortened))
                    RowLine()
                    recoveryRow("Folder", info.directoryURL.lastPathComponent)
                    RowLine()
                    recoveryRow("Reason", info.errorSummary)
                }

                PageSection(title: "Preserved files",
                            note: info.files.isEmpty ? nil : "Keep together") {
                    if info.files.isEmpty {
                        Text("No files could be copied.")
                            .font(.appCallout)
                            .foregroundStyle(Palette.textSecondary)
                            .padding(.bottom, 14)
                    }
                    ForEach(Array(info.files.enumerated()), id: \.element.path) { index, file in
                        if index > 0 { RowLine() }
                        HStack(spacing: 12) {
                            IconWell(symbol: file.pathExtension == "txt" ? "doc.text" : "externaldrive")
                            Text(file.lastPathComponent)
                                .font(.appCallout)
                                .foregroundStyle(Palette.textPrimary)
                                .lineLimit(2)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.vertical, 10)
                    }
                }

                PageNote("These raw SQLite files cannot be restored from the normal JSON backup screen. Save them somewhere safe if you want a developer or support person to attempt manual recovery.")

                VStack(spacing: 8) {
                    if !info.files.isEmpty {
                        ShareLink(items: info.files) {
                            pill("Save recovery files", symbol: "square.and.arrow.up",
                                 ink: Palette.canvas, fill: Palette.textPrimary)
                        }
                        .buttonStyle(PressableButtonStyle(haptic: false))
                    }
                    if onDelete != nil {
                        Button {
                            Haptics.tap()
                            confirmingDelete = true
                        } label: {
                            pill("Delete recovery files", symbol: "trash",
                                 ink: Palette.danger, fill: Palette.card)
                        }
                        .buttonStyle(PressableButtonStyle(haptic: false))
                    }
                }
                .padding(.horizontal, 10)
            }
            .padding(Metrics.tileGap)
            .padding(.bottom, 20)
        }
        .appCanvas()
        .bluePage("Data recovery", symbol: showsDoneButton ? "xmark" : "chevron.left",
                  label: showsDoneButton ? "Done" : "Back")
        .confirmationDialog("Delete the recovery files?",
                            isPresented: $confirmingDelete,
                            titleVisibility: .visible) {
            Button("Delete recovery files", role: .destructive) {
                Haptics.warning()
                dismiss()
                onDelete?()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("The copy of your old study data is removed from this phone. Save the files first if you might want them later. This can't be undone.")
        }
    }

    /// `PrimaryButton`'s shape, for a share link that cannot be one.
    private func pill(_ title: String, symbol: String, ink: Color, fill: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 16, weight: .semibold)).decorative()
            Text(title).font(.appHeadline)
        }
        .foregroundStyle(ink)
        .frame(maxWidth: .infinity)
        .relaxedFrame(height: 58)
        .background(Capsule(style: .continuous).fill(fill))
    }

    private func recoveryRow(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.appFootnote)
                .foregroundStyle(Palette.textSecondary)
            Text(value)
                .font(.appCallout)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}
