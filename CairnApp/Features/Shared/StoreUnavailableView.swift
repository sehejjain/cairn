import SwiftUI

/// Offers a retry or an explicitly confirmed fresh start in a separate store.
struct StoreUnavailableView: View {
    @Environment(AppModel.self) private var model
    @State private var confirmingFreshStart = false
    @State private var freshStartError: String?

    var body: some View {
        ScrollView {
            content
                .padding(32)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .cairnCanvas()
        .alert("Start fresh on this device?", isPresented: $confirmingFreshStart) {
            Button("Cancel", role: .cancel) { }
            Button("Start Fresh", role: .destructive, action: startFresh)
        } message: {
            Text("""
                Cairn will open an empty store with iCloud Sync off. Your previous database stays on this device, \
                and your iCloud data stays intact. You can connect again with a new SimpleFIN setup token.
                """)
        }
    }

    private var content: some View {
        VStack(spacing: CairnTheme.Spacing.l) {
            Image(systemName: "externaldrive.badge.exclamationmark")
                .font(.system(.largeTitle, design: .default, weight: .semibold))
                .foregroundStyle(CairnTheme.warning)
                .accessibilityHidden(true)

            VStack(spacing: 10) {
                Text("Cairn couldn’t open your data")
                    .font(.title2.weight(.semibold))
                Text("Try opening your existing database again, or start fresh on this device.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let failure = model.storeFailure {
                Text(failure)
                    .font(.footnote.monospaced())
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .textSelection(.enabled)
                    .padding(12)
                    .frame(maxWidth: 520)
                    .background(
                        CairnTheme.surfaceInset,
                        in: RoundedRectangle(cornerRadius: CairnTheme.controlRadius, style: .continuous)
                    )
            }

            Button("Try Again") {
                freshStartError = nil
                model.retryStoreOpen()
            }
            .buttonStyle(.cairnProminent)
            .frame(maxWidth: 320)

            Button("Start Fresh on This Device") {
                confirmingFreshStart = true
            }
            .buttonStyle(.cairnSecondary)
            .frame(maxWidth: 320)

            if let freshStartError {
                Text("Cairn couldn’t create a fresh store. \(freshStartError)")
                    .font(.footnote)
                    .foregroundStyle(CairnTheme.negative)
                    .multilineTextAlignment(.center)
            }

            Text("If this keeps happening, check that the device has free space and try again.")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func startFresh() {
        do {
            try model.startFreshAfterStoreFailure()
        } catch {
            freshStartError = error.localizedDescription
        }
    }
}
