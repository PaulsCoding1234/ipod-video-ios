// SPDX-License-Identifier: GPL-2.0-or-later
import SwiftUI

@main
struct iPodVideoApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var ready = Firmware.isInstalled

    init() {
        if Firmware.isInstalled { Self.startEmulator() }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if ready {
                    ContentView()
                } else {
                    SetupView {
                        Self.startEmulator()
                        ready = true
                    }
                }
            }
            .onChange(of: scenePhase) { phase in
                if phase == .background { ipodcore_pause(true) }
                if phase == .active { ipodcore_pause(false) }
            }
        }
    }

    private static func startEmulator() {
        ipodcore_start(Firmware.system.path, Firmware.disk.path)
    }
}

struct ContentView: View {
    @State private var started = false

    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height
            let layout = landscape ? AnyLayout(HStackLayout(spacing: 24))
                                   : AnyLayout(VStackLayout(spacing: 0))
            layout {
                screen
                    .frame(maxWidth: landscape ? .infinity : 520)
                    .padding(landscape ? 0 : 20)
                if !landscape { Spacer(minLength: 0) }
                ClickWheel()
                    .aspectRatio(1, contentMode: .fit)
                    .frame(maxWidth: 380, maxHeight: 380)
                    .padding(landscape ? 0 : 28)
                if !landscape { Spacer(minLength: 0) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(landscape ? 16 : 0)
        }
        .background(Color(white: 0.93).ignoresSafeArea())
        .persistentSystemOverlays(.hidden)
    }

    private var screen: some View {
        IPodScreen(started: $started)
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
            .overlay {
                if !started {
                    ProgressView("Starting iPod").tint(.white).foregroundStyle(.white)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .padding(8)
            .background(.black, in: RoundedRectangle(cornerRadius: 12))
    }
}
