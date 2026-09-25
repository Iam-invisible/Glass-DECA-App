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
            VStack(alignment: .leading, spacing: Metrics.sectionSpacing) {
                VStack(alignment: .leading, spacing: 8) {
                    Image(systemName: "externaldrive.badge.exclamationmark")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(Palette.emphasis)
                    Text("Your previous data was preserved")
                        .font(.appTitle)
                        .foregroundStyle(Palette.textPrimary)
                    Text("Glass could not open the previous study database, so it preserved the original files in a recovery folder before starting a new local database. Nothing in that failed store was discarded.")
                        .font(.appCallout)
                        .foregroundStyle(Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Label("Recovery details", systemImage: "info.circle.fill")
                        .font(.appCaptionBold)
                        .foregroundStyle(Palette.accent)
                    recoveryRow("Created", info.createdAt.formatted(date: .abbreviated, time: .shortened))
                    recoveryRow("Folder", info.directoryURL.lastPathComponent)
                    recoveryRow("Reason", info.errorSummary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .appCard()

                VStack(alignment: .leading, spacing: 9) {
                    SectionHeader(title: "Preserved files",
                                  subtitle: info.files.isEmpty ? "No files could be copied." : "Keep these files together.")
                    ForEach(info.files, id: \.path) { file in
                        HStack(spacing: 10) {
                            Image(systemName: file.pathExtension == "txt" ? "doc.text" : "externaldrive")
                                .foregroundStyle(Palette.accent)
                                .frame(width: 22)
                            Text(file.lastPathComponent)
                                .font(.appFootnote)
                                .foregroundStyle(Palette.textPrimary)
                                .lineLimit(2)
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 3)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .appCard()

                if !info.files.isEmpty {
                    ShareLink(items: info.files) {
                        Label("Save recovery files", systemImage: "square.and.arrow.up")
                            .font(.appBodyMedium)
                            .foregroundStyle(Palette.canvas)
                            .frame(maxWidth: .infinity)
                            .relaxedFrame(height: 52)
                            .background(
                                RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                                    .fill(Palette.accent)
                            )
                    }
                    .buttonStyle(PressableButtonStyle(haptic: false))
                }

                Text("These raw SQLite files cannot be restored from the normal JSON backup screen. Save them somewhere safe if you want a developer or support person to attempt manual recovery.")
                    .font(.appFootnote)
                    .foregroundStyle(Palette.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)

                if onDelete != nil {
                    Button {
                        Haptics.tap()
                        confirmingDelete = true
                    } label: {
                        Label("Delete recovery files", systemImage: "trash")
                            .font(.appBodyMedium)
                            .foregroundStyle(Palette.danger)
                            .frame(maxWidth: .infinity)
                            .relaxedFrame(height: 52)
                            .background(
                                RoundedRectangle(cornerRadius: Metrics.controlRadius, style: .continuous)
                                    .fill(Palette.card)
                            )
                    }
                    .buttonStyle(PressableButtonStyle(haptic: false))
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 18)
        }
        .appCanvas()
        .navigationTitle("Data recovery")
        .navigationBarTitleDisplayMode(.inline)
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
        .toolbar {
            if showsDoneButton {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func recoveryRow(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.appCaptionBold)
                .foregroundStyle(Palette.textSecondary)
            Text(value)
                .font(.appFootnote)
                .foregroundStyle(Palette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
