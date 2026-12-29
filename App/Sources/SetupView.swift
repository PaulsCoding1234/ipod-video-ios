// SPDX-License-Identifier: GPL-2.0-or-later
import SwiftUI
import UniformTypeIdentifiers

/// Shown until Apple's iPod software is on this device.
struct SetupView: View {
    let done: () -> Void
    @State private var working = false
    @State private var choosing = false
    @State private var message: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: "ipod").font(.system(size: 64)).foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text("Set up your iPod").font(.title.bold())
                Text("This app does not contain Apple's iPod software. It can download version 1.3 for the iPod video from Apple's server (6.5 MB). It stays on this device.")
                    .multilineTextAlignment(.center)
                if working {
                    ProgressView("Setting up")
                } else {
                    Button("Download from Apple") { run { try await Firmware.download() } }
                        .buttonStyle(.borderedProminent)
                    Button("Choose iPod_13.1.3.ipsw") { choosing = true }
                }
                if let message {
                    Text(message).foregroundStyle(.red).multilineTextAlignment(.center)
                }
            }
            .controlSize(.large)
            .frame(maxWidth: 420)
            .padding(28)
            .frame(maxWidth: .infinity)
        }
        .background(Color(white: 0.93).ignoresSafeArea())
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.data]) { result in
            switch result {
            case .success(let url): run { try await Firmware.install(file: url) }
            case .failure(let error): message = error.localizedDescription
            }
        }
    }

    private func run(_ work: @escaping () async throws -> Void) {
        working = true
        message = nil
        Task { @MainActor in
            do {
                try await work()
                done()
            } catch {
                message = error.localizedDescription
                working = false
            }
        }
    }
}
