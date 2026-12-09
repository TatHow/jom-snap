import SwiftUI

/// The phone screen. With a TV connected the phone shows host controls; without one it shows the game.
struct PhoneRootView: View {
    @ObservedObject var engine: GameEngine
    @State private var showPanel = false

    var body: some View {
        Group {
            if engine.tvConnected {
                HStack(spacing: 0) {
                    VStack(spacing: 10) {
                        Label("Showing on TV", systemImage: "tv.fill")
                            .font(.headline)
                            .foregroundStyle(.white)
                        GameScreenView(engine: engine, isTV: false)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    NavigationStack { HostPanel(engine: engine) }
                        .frame(width: 340)
                }
                .background(Color.black.ignoresSafeArea())
            } else {
                ZStack(alignment: .topTrailing) {
                    GameScreenView(engine: engine, isTV: false)
                    Button {
                        showPanel = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(12)
                            .background(Circle().fill(Color.black.opacity(0.5)))
                    }
                    .padding(.top, 14)
                    .padding(.trailing, 24)
                }
                .sheet(isPresented: $showPanel) {
                    NavigationStack {
                        HostPanel(engine: engine)
                            .toolbar {
                                ToolbarItem(placement: .confirmationAction) { Button("Done") { showPanel = false } }
                            }
                    }
                }
            }
        }
        .persistentSystemOverlays(.hidden)
    }
}

/// Tap controls for the host: a fallback for setup and accessibility.
struct HostPanel: View {
    @ObservedObject var engine: GameEngine

    var body: some View {
        Form {
            Section("Game") {
                Text(statusText).font(.subheadline).foregroundStyle(.secondary)
                switch engine.phase {
                case .setup:
                    Button("Start with \(engine.players.count) player\(engine.players.count == 1 ? "" : "s")") { engine.lockPlayers() }
                        .disabled(engine.players.isEmpty)
                case .results:
                    Button("Play again") { engine.startMatch() }
                    Button("New players") { engine.redoSetup() }
                case .needsCamera:
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                default:
                    Button(engine.isPaused ? "Resume" : "Pause") { engine.togglePause() }
                    Button("Skip ahead") { engine.skip() }
                    Button("End match", role: .destructive) { engine.endMatch() }
                }
                if engine.phase != .setup && engine.phase != .results {
                    Button("New players") { engine.redoSetup() }
                }
            }

            Section("Snapshots") {
                NavigationLink("Snapshot gallery (\(engine.snapshots.count))") { GalleryView(engine: engine) }
                    .disabled(engine.snapshots.isEmpty)
            }

            Section("Settings") {
                Picker("Camera", selection: $engine.settings.useFrontCamera) {
                    Text("Front").tag(true)
                    Text("Back").tag(false)
                }
                Stepper("Rounds per match: \(engine.settings.roundsPerMatch)", value: $engine.settings.roundsPerMatch, in: 3...10)
                VStack(alignment: .leading) {
                    Text("TV delay: \(engine.settings.tvDelay, specifier: "%.1f") s")
                    Slider(value: $engine.settings.tvDelay, in: 0...1.5, step: 0.1)
                }
                Toggle("Upper body only (small rooms)", isOn: $engine.settings.upperBodyOnly)
                Toggle("Durian boxes", isOn: $engine.settings.durianSkin)
                Toggle("Announcer voice", isOn: $engine.settings.announcer)
                Toggle("Malaysian voice lines (Jom! Alamak!)", isOn: $engine.settings.malaysianVoice)
            }

            Section {
                Text("Gestures: raise both hands to lock in or play again. Both hands on your head for 1 s pauses. A T-pose for 1 s skips ahead.")
                Text("Privacy: all camera processing stays on this iPhone. Face avatars are kept only while the app is open. Snapshots are saved only when you tap Save.")
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .navigationTitle("Jom Snap!")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var statusText: String {
        switch engine.phase {
        case .needsCamera: return "Camera access is off."
        case .setup: return "\(engine.players.count) player(s) in frame. Each raises both hands to lock in."
        case .results: return "Match over."
        default: return "Round \(engine.round + 1) of \(engine.totalRounds)"
        }
    }
}

struct GalleryView: View {
    @ObservedObject var engine: GameEngine

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                ForEach(engine.snapshots.reversed()) { s in
                    NavigationLink {
                        SnapshotDetail(engine: engine, snapshot: s)
                    } label: {
                        SnapshotCard(snapshot: s, players: engine.players, settings: engine.settings)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
            .padding()
        }
        .navigationTitle("Snapshots")
    }
}

struct SnapshotDetail: View {
    @ObservedObject var engine: GameEngine
    let snapshot: Snapshot
    @State private var confirmSave = false
    @State private var status: String?
    @State private var rendered: UIImage?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                SnapshotCard(snapshot: snapshot, players: engine.players, settings: engine.settings)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                HStack {
                    Button {
                        confirmSave = true
                    } label: {
                        Label("Save to Photos", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(.borderedProminent)
                    if let img = rendered {
                        let image = Image(uiImage: img)
                        ShareLink(item: image, preview: SharePreview("Jom Snap!", image: image)) {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.bordered)
                    }
                }
                if let status { Text(status).font(.footnote).foregroundStyle(.secondary) }
            }
            .padding()
        }
        .navigationTitle(snapshot.title)
        .onAppear { rendered = engine.renderImage(snapshot) }
        .confirmationDialog("Save this snapshot to Photos?", isPresented: $confirmSave, titleVisibility: .visible) {
            Button("Save") {
                engine.save(snapshot) { ok in status = ok ? "Saved to Photos." : "Couldn't save. Check Photos access in Settings." }
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}
