import SwiftUI

/// The phone screen. With a TV connected the phone shows host controls; without one it shows the game.
struct PhoneRootView: View {
    @ObservedObject var engine: GameEngine
    @State private var showPanel = false

    var body: some View {
        Group {
            if engine.tvConnected && !engine.settings.tabletop {
                // The TV shows the game. Keep the phone dark (saves battery and heat); tap to show host controls.
                ZStack {
                    Color.black.ignoresSafeArea()
                    if showPanel {
                        NavigationStack {
                            HostPanel(engine: engine)
                                .toolbar {
                                    ToolbarItem(placement: .confirmationAction) { Button("Hide") { showPanel = false } }
                                }
                        }
                        .preferredColorScheme(.dark)
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "tv").font(.system(size: 28))
                            Text("Playing on TV · tap for controls").font(.footnote)
                        }
                        .foregroundStyle(Color.white.opacity(0.18))
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { if !showPanel { showPanel = true } }
                .onAppear { ScreenDimmer.dim() }
                .onDisappear { ScreenDimmer.restore() }
                .onChange(of: showPanel) { _, shown in shown ? ScreenDimmer.restore() : ScreenDimmer.dim() }
            } else {
                ZStack(alignment: .topTrailing) {
                    GameScreenView(engine: engine, isTV: false, boost: engine.settings.tabletop ? 1.25 : 1)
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

/// Turns the phone's brightness down while the TV is showing the game, and back up afterwards.
enum ScreenDimmer {
    private static var saved: CGFloat?

    static func dim() {
        guard saved == nil, let screen = phoneScreen else { return }
        saved = screen.brightness
        screen.brightness = 0.02
    }

    static func restore() {
        guard let b = saved, let screen = phoneScreen else { return }
        screen.brightness = b
        saved = nil
    }

    private static var phoneScreen: UIScreen? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .first { $0.session.role == .windowApplication }?.screen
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
                case .menu:
                    ForEach(BoxStage.allCases) { stage in
                        Button {
                            engine.pick(stage: stage)
                        } label: {
                            Label("Dodge & Grab \(stage.number): \(stage.title) " + String(repeating: "★", count: engine.stageStars[stage.rawValue] ?? 0),
                                  systemImage: ModeKind.boxDodge.symbol)
                        }
                    }
                    Button {
                        engine.startParty()
                    } label: {
                        Label("Party mode (3 random games)", systemImage: "party.popper.fill")
                    }
                    ForEach(ModeKind.allCases.filter { $0 != .boxDodge }) { kind in
                        Button {
                            engine.startMatch(kind)
                        } label: {
                            Label("Play \(kind.title)", systemImage: kind.symbol)
                        }
                    }
                case .results:
                    Button("Play again") { engine.startMatch() }
                    if engine.mode.kind == .boxDodge && !engine.isParty, let next = engine.nextStage {
                        Button("Next stage: \(next.title)") { engine.pick(stage: next) }
                    }
                    Button("Game menu") { engine.openMenu() }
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

            if engine.phase == .setup && !engine.players.isEmpty && !ProfileStore.shared.profiles.isEmpty {
                Section {
                    ForEach(engine.players) { p in
                        Picker(selection: Binding(get: { p.profileID }, set: { engine.setProfile($0, for: p.id) })) {
                            Text("Guest").tag(UUID?.none)
                            ForEach(ProfileStore.shared.profiles) { prof in
                                Text(prof.name).tag(UUID?.some(prof.id))
                            }
                        } label: {
                            HStack(spacing: 10) {
                                AvatarView(player: p, size: 36)
                                Text("Player \(p.id + 1)")
                                if engine.mainPlayer?.id == p.id {
                                    Image(systemName: "crown.fill").foregroundStyle(Theme.sun)
                                }
                                if engine.manualProfiles.contains(p.id) {
                                    Image(systemName: "hand.tap.fill").foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                } header: {
                    Text("Who's who")
                } footer: {
                    Text("Players are matched to saved profiles by face while they get ready. If one is wrong, pick the right profile here. Once the game starts, each player keeps their profile and the game follows their body. The crown marks the main player, who runs menus, pause and skip: the highest-priority person in frame. Set the priority order by dragging profiles on the Profiles screen.")
                }
            }

            Section("Players") {
                NavigationLink {
                    ProfilesView(engine: engine)
                } label: {
                    Label("Profiles (\(ProfileStore.shared.profiles.count))", systemImage: "person.crop.circle.badge.checkmark")
                }
            }

            Section("Snapshots") {
                NavigationLink("Snapshot gallery (\(engine.snapshots.count))") { GalleryView(engine: engine) }
            }

            Section {
                Label(engine.settings.tabletop ? "Tabletop mode" : "TV mode",
                      systemImage: engine.settings.tabletop ? "iphone.gen3" : "tv")
            } footer: {
                Text(engine.settings.tabletop
                     ? "No TV connected: the game plays on this screen with the back wide camera, upper body and faces. Turn on AirPlay Screen Mirroring to switch to TV mode."
                     : "AirPlay is on: the TV shows the game and players use their whole body. Turn AirPlay off to switch to tabletop mode.")
            }

            Section("Settings") {
                if engine.settings.tabletop {
                    Picker("Tabletop screen", selection: $engine.settings.tabletopOrientation) {
                        ForEach(TabletopOrientation.allCases) { Text($0.label).tag($0) }
                    }
                }
                Picker("Camera", selection: $engine.settings.camera) {
                    ForEach(CameraChoice.allCases) { Text($0.label).tag($0) }
                }
                Toggle("Mirror view", isOn: $engine.settings.mirrorView)
                Picker("Camera rotation", selection: $engine.settings.cameraRotation) {
                    Text("Auto").tag(-1)
                    Text("0°").tag(0)
                    Text("90°").tag(90)
                    Text("180°").tag(180)
                    Text("270°").tag(270)
                }
                Stepper("Rounds per match: \(engine.settings.roundsPerMatch)", value: $engine.settings.roundsPerMatch, in: 3...10)
                VStack(alignment: .leading) {
                    Text("TV delay: \(engine.settings.tvDelay, specifier: "%.1f") s")
                    Slider(value: $engine.settings.tvDelay, in: 0...1.5, step: 0.1)
                }
                Toggle("Upper body only (small rooms)", isOn: $engine.settings.upperBodyOnly)
                Toggle("Announcer voice", isOn: $engine.settings.announcer)
            }

            Section {
                Text("Gestures: raise both hands to lock in or open the game menu. In the menu, raise a hand to point and hold still to pick. Only the main player (the crown: the highest-priority profile in frame, set by dragging on the Profiles screen) can pause or skip, and only between rounds: cross your forearms in an X in front of your chest for 2 s to pause (a Pausing meter shows first), or hold a T-pose for 1 s to skip ahead. Anyone raises both hands to carry on. The Pause button here works any time.")
                Text("Privacy: all camera processing stays on this iPhone. Guest face pictures are kept only while the app is open. Profiles (name, picture and face prints for recognition) are saved on this iPhone only when you create one, and you can delete them any time. Snapshots are saved only when you tap Save.")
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
        case .menu: return "Pick a game: point with a raised hand and hold, or tap below."
        default: return "Round \(engine.round + 1) of \(engine.totalRounds)"
        }
    }
}

struct GalleryView: View {
    @ObservedObject var engine: GameEngine
    @State private var selecting = false
    @State private var selected = Set<UUID>()
    @State private var confirmDelete = false

    var body: some View {
        ScrollView {
            if engine.snapshots.isEmpty {
                Text("No snapshots yet.").foregroundStyle(.secondary).padding(.top, 40)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 12)], spacing: 12) {
                ForEach(engine.snapshots.reversed()) { s in
                    if selecting {
                        Button {
                            if selected.contains(s.id) { selected.remove(s.id) } else { selected.insert(s.id) }
                        } label: {
                            card(s)
                                .overlay(alignment: .topTrailing) {
                                    Image(systemName: selected.contains(s.id) ? "checkmark.circle.fill" : "circle")
                                        .font(.title)
                                        .foregroundStyle(selected.contains(s.id) ? Color.accentColor : Color.white)
                                        .shadow(radius: 3)
                                        .padding(8)
                                }
                                .opacity(selected.isEmpty || selected.contains(s.id) ? 1 : 0.6)
                        }
                        .buttonStyle(.plain)
                    } else {
                        NavigationLink {
                            SnapshotDetail(engine: engine, snapshot: s)
                        } label: {
                            card(s)
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle(selecting ? "\(selected.count) selected" : "Snapshots")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if selecting {
                    Button(selected.count == engine.snapshots.count ? "Select None" : "Select All") {
                        if selected.count == engine.snapshots.count { selected = [] } else { selected = Set(engine.snapshots.map(\.id)) }
                    }
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    .disabled(selected.isEmpty)
                    Button("Done") {
                        selecting = false
                        selected = []
                    }
                } else {
                    Button("Select") { selecting = true }
                        .disabled(engine.snapshots.isEmpty)
                }
            }
        }
        .confirmationDialog("Delete \(selected.count) snapshot\(selected.count == 1 ? "" : "s")?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                engine.deleteSnapshots(selected)
                selected = []
                selecting = false
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func card(_ s: Snapshot) -> some View {
        SnapshotCard(snapshot: s, players: engine.players, settings: engine.settings)
            .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

struct SnapshotDetail: View {
    @ObservedObject var engine: GameEngine
    let snapshot: Snapshot
    @State private var confirmSave = false
    @State private var status: String?
    @State private var rendered: UIImage?
    @State private var confirmDelete = false
    @Environment(\.dismiss) private var dismiss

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
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Label("Delete", systemImage: "trash")
                    }
                    .buttonStyle(.bordered)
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
        .confirmationDialog("Delete this snapshot?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                engine.deleteSnapshots([snapshot.id])
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}

// MARK: - Profiles

/// Saved players: create one with a properly taken profile picture, rename, delete, or save a guest.
struct ProfilesView: View {
    @ObservedObject var engine: GameEngine
    @ObservedObject private var store = ProfileStore.shared
    @State private var newName = ""
    @State private var savingGuest: Player?
    @State private var confirmDeleteAll = false

    private var guests: [Player] { engine.players.filter { $0.profileID == nil && $0.avatar != nil } }

    var body: some View {
        List {
            Section {
                NavigationLink {
                    ProfileCaptureView(engine: engine)
                } label: {
                    Label("New profile", systemImage: "person.crop.circle.badge.plus")
                }
            } footer: {
                Text("Stand in front of the game camera and take a profile picture. In a game, Jom Snap! recognizes your face and shows your name and picture.")
            }

            if !store.profiles.isEmpty {
                Section {
                    ForEach(Array(store.profiles.enumerated()), id: \.element.id) { index, p in
                        NavigationLink {
                            ProfileEditView(engine: engine, profileID: p.id)
                        } label: {
                            HStack(spacing: 12) {
                                PriorityBadge(rank: index + 1)
                                profileImage(p).frame(width: 48, height: 48).clipShape(Circle())
                                    .overlay(Circle().stroke(p.color, lineWidth: 3))
                                VStack(alignment: .leading) {
                                    Text(p.name).font(.headline)
                                    if engine.players.contains(where: { $0.profileID == p.id }) {
                                        Text("Playing now").font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                    .onMove { from, to in store.move(fromOffsets: from, toOffset: to) }
                    .onDelete { idx in
                        store.delete(Set(idx.map { store.profiles[$0].id }))
                        engine.refreshProfileNames()
                    }
                } header: {
                    Text("Priority order")
                } footer: {
                    Text("Drag to reorder (press and hold a profile, or tap Edit). The highest profile in frame is the main player, who wears the crown and runs menus, pause and skip. Anyone lower, kids included, takes over when nobody higher is playing. Guests come last.")
                }
            }

            if !guests.isEmpty {
                Section("Guests playing now") {
                    ForEach(guests) { g in
                        Button {
                            newName = ""
                            savingGuest = g
                        } label: {
                            HStack(spacing: 12) {
                                AvatarView(player: g, size: 48)
                                Text("Save \(g.name) as a profile")
                            }
                        }
                    }
                }
            }

            if !store.profiles.isEmpty {
                Section {
                    Button("Delete all profiles and face data", role: .destructive) { confirmDeleteAll = true }
                }
            }
        }
        .navigationTitle("Profiles")
        .toolbar { if store.profiles.count > 1 { EditButton() } }
        .alert("Name this player", isPresented: Binding(get: { savingGuest != nil }, set: { if !$0 { savingGuest = nil } })) {
            TextField("Name", text: $newName)
            Button("Save") {
                if let g = savingGuest { engine.saveGuest(g.id, name: newName) }
                savingGuest = nil
            }
            Button("Cancel", role: .cancel) { savingGuest = nil }
        }
        .confirmationDialog("Delete every profile, picture and face print on this iPhone?", isPresented: $confirmDeleteAll, titleVisibility: .visible) {
            Button("Delete all", role: .destructive) {
                store.deleteAll()
                engine.refreshProfileNames()
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    @ViewBuilder private func profileImage(_ p: Profile) -> some View {
        if let img = p.image {
            Image(decorative: img, scale: 1).resizable().scaledToFill()
        } else {
            Circle().fill(p.color)
        }
    }
}

/// Takes a profile picture with the game camera: live preview with a face guide, a 3-2-1 countdown,
/// then a check that a clear face was found.
struct ProfileCaptureView: View {
    @ObservedObject var engine: GameEngine
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var countdown: Int?
    @State private var shot: VisionJobs.ProfileShot?
    @State private var extraSignature: [Float]?
    @State private var message: String?
    @State private var busy = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                ZStack {
                    if let shot {
                        Image(decorative: shot.photo, scale: 1).resizable().scaledToFill()
                    } else if let frame = engine.liveFrame {
                        Image(decorative: frame, scale: 1).resizable().scaledToFill()
                    } else {
                        Color.black
                    }
                    if shot == nil {
                        Circle().stroke(Color.white, style: StrokeStyle(lineWidth: 4, dash: [12, 8]))
                            .padding(40)
                        if let c = countdown {
                            Text("\(c)").font(.system(size: 120, weight: .black, design: .rounded))
                                .foregroundStyle(.white).shadow(radius: 8)
                        }
                    }
                }
                .frame(width: 280, height: 280)
                .clipShape(Circle())
                .overlay(Circle().stroke(Theme.coral, lineWidth: 6))

                Text(shot == nil
                     ? "Stand in front of the game camera, about 1 m away, facing it. Look at the camera and smile!"
                     : "Looking good! Save it, or take another.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                if let message { Text(message).foregroundStyle(.red).multilineTextAlignment(.center) }

                TextField("Name", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.words)
                    .frame(maxWidth: 320)

                if shot == nil {
                    Button {
                        startCountdown()
                    } label: {
                        Label("Take profile picture", systemImage: "camera.fill").frame(maxWidth: 280)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(busy || countdown != nil)
                } else {
                    HStack {
                        Button("Retake") {
                            shot = nil
                            message = nil
                        }
                        .buttonStyle(.bordered)
                        Button("Save profile") {
                            guard let shot else { return }
                            ProfileStore.shared.add(name: name, photo: shot.photo,
                                                    signatures: [shot.signature] + (extraSignature.map { [$0] } ?? []))
                            dismiss()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .padding()
        }
        .navigationTitle("New profile")
    }

    private func startCountdown() {
        message = nil
        countdown = 3
        func step(_ n: Int) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                if n > 1 {
                    countdown = n - 1
                    SoundFX.shared.tick()
                    step(n - 1)
                } else {
                    countdown = nil
                    busy = true
                    SoundFX.shared.shutter()
                    engine.captureProfileShot { result, extra in
                        busy = false
                        if let result, result.quality >= 0.2 {
                            shot = result
                            extraSignature = extra
                        } else {
                            message = result == nil ? "No face found. Move a little closer and face the camera." : "That one was blurry. Hold still and try again."
                        }
                    }
                }
            }
        }
        SoundFX.shared.tick()
        step(3)
    }
}

/// "#1", "#2"... next to each profile; #1 gets a crown.
struct PriorityBadge: View {
    let rank: Int

    var body: some View {
        ZStack {
            Circle().fill(rank == 1 ? Theme.sun : Color.secondary.opacity(0.2))
            if rank == 1 {
                Image(systemName: "crown.fill").font(.system(size: 13, weight: .black)).foregroundStyle(Theme.navy)
            } else {
                Text("\(rank)").font(.system(size: 14, weight: .black, design: .rounded))
            }
        }
        .frame(width: 28, height: 28)
    }
}

/// Edit a saved profile's name.
struct ProfileEditView: View {
    @ObservedObject var engine: GameEngine
    let profileID: UUID
    @ObservedObject private var store = ProfileStore.shared
    @State private var name = ""

    var body: some View {
        Form {
            if let p = store.profile(profileID) {
                Section {
                    HStack {
                        Spacer()
                        Group {
                            if let img = p.image {
                                Image(decorative: img, scale: 1).resizable().scaledToFill()
                            } else {
                                Circle().fill(p.color)
                            }
                        }
                        .frame(width: 120, height: 120).clipShape(Circle())
                        .overlay(Circle().stroke(p.color, lineWidth: 5))
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                }
                Section("Name") {
                    TextField("Name", text: $name)
                        .textInputAutocapitalization(.words)
                        .onSubmit { save() }
                }
            }
        }
        .navigationTitle("Edit profile")
        .onAppear {
            if let p = store.profile(profileID) {
                name = p.name
            }
        }
        .onDisappear { save() }
    }

    private func save() {
        store.rename(profileID, to: name)
        engine.refreshProfileNames()
    }
}
