import SwiftUI
import MediaPlayer
import AVKit
import UIKit

struct NowPlayingView: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var player: PlaybackService
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lyrics = false
    @State private var queue = false
    @State private var album: AlbumDestination?
    @State private var timer = false
    @State private var editing = false
    @State private var playbackOptions = false
    @State private var artistName: String?
    @State private var options = false
    @State private var artistCredits = false
    @State private var bookmarks = false
    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                ScrollView {
                    if let song = player.currentSong {
                        VStack(spacing: 16) {
                            Button { album = AlbumDestination(name: AlbumIdentity.key(for: song)) } label: {
                                HStack(spacing: 7) { Text(song.album).lineLimit(1); Image(systemName: "chevron.right").font(.caption2.bold()) }.font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityLabel("Open album \(song.album)").accessibilityIdentifier("nowPlaying.album")
                            ArtworkView(song: song, size: max(130, min(350, min(proxy.size.width - 52, proxy.size.height * 0.43))), fullSize: true, cornerRadius: 12)
                                .shadow(color: .black.opacity(0.35), radius: 28, y: 16)
                                .scaleEffect(player.isPlaying ? 1 : 0.88)
                                .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.8), value: player.isPlaying)
                                .padding(.vertical, 10)
                            trackDetails(song)
                            AudioFormatBadge(song: song)
                            PlaybackTimeline()
                            transport
                            SystemVolumeControl().frame(height: 34).accessibilityLabel("Volume")
                            HStack {
                                Button { lyrics = true } label: { Label("Lyrics", systemImage: "quote.bubble.fill").font(.subheadline.bold()).padding(.horizontal, 17).frame(height: 44).background(.white.opacity(0.13), in: Capsule()) }
                                    .accessibilityLabel("Open lyrics").accessibilityIdentifier("nowPlaying.lyrics")
                                Spacer(minLength: 8)
                                RoutePicker().frame(width: 44, height: 44).accessibilityLabel("Choose audio output")
                                Spacer(minLength: 8)
                                Button { queue = true } label: { Image(systemName: "list.bullet").font(.title3).frame(width: 48, height: 44).background(.white.opacity(0.13), in: Capsule()) }
                                    .accessibilityLabel("Open playback queue").accessibilityIdentifier("nowPlaying.queue")
                            }
                        }.padding(.horizontal, 26).padding(.top, 12).padding(.bottom, 32).frame(maxWidth: 540).frame(maxWidth: .infinity)
                    } else { ContentUnavailableView("Nothing playing", systemImage: "music.note") }
                }.frame(width: proxy.size.width, height: proxy.size.height)
            }
            .background { ImmersiveArtworkBackground(song: player.currentSong).ignoresSafeArea() }
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button { dismiss() } label: { Image(systemName: "chevron.down").font(.title3.weight(.semibold)).frame(width: 44, height: 44) }.accessibilityLabel("Close Now Playing") }
                ToolbarItem(placement: .principal) { Text("NOW PLAYING").font(.caption.weight(.bold)).tracking(2) }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { options = true } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44) }
                        .accessibilityLabel("Now Playing options").accessibilityIdentifier("nowPlaying.options")
                }
            }
            .confirmationDialog("Now Playing", isPresented: $options, titleVisibility: .hidden) {
                        if let song = player.currentSong {
                            Button("View album", systemImage: "square.stack.fill") { album = AlbumDestination(name: AlbumIdentity.key(for: song)) }
                            Button(song.isFavourite ? "Remove favourite" : "Add favourite", systemImage: "heart") { Task { await library.favourite(song) } }
                            Button("View artist", systemImage: "person.fill") {
                                let names = ArtistCredits.names(artist: song.artist, title: song.title)
                                if names.count == 1 { artistName = names.first } else { artistCredits = true }
                            }
                            Button("Edit details", systemImage: "pencil") { editing = true }
                        }
                        Button(player.sleepTimer.isActive ? "Sleep timer (on)" : "Sleep timer", systemImage: "moon.zzz") { timer = true }
                        Button("Bookmarks & A-B repeat", systemImage: "bookmark") { bookmarks = true }
                        Button("Playback settings", systemImage: "slider.horizontal.3") { playbackOptions = true }
                        Button("Queue", systemImage: "list.bullet") { queue = true }
                        Button("Show lyrics", systemImage: "quote.bubble") { lyrics = true }
            }
            .fullScreenCover(isPresented: $lyrics) { LyricsView() }
            .sheet(isPresented: $queue) { QueueView() }
            .sheet(isPresented: $bookmarks) { NavigationStack { BookmarksView().toolbar { Button("Done") { bookmarks = false } } } }
            .sheet(isPresented: $timer) { SleepTimerView() }
            .sheet(isPresented: $editing) { if let song = player.currentSong { SongEditorView(song: song) } }
            .sheet(isPresented: $artistCredits) { if let song = player.currentSong { ArtistCreditsView(song: song) } }
            .sheet(isPresented: $playbackOptions) {
                NavigationStack { PlaybackOptionsView().toolbar { Button("Done") { playbackOptions = false } } }
            }
            .sheet(item: Binding(get: { artistName.map { AlbumDestination(name: $0) } }, set: { artistName = $0?.name })) { destination in
                NavigationStack { ArtistDetailView(name: destination.name).toolbar { Button("Done") { artistName = nil } } }
            }
            .sheet(item: $album) { destination in
                NavigationStack {
                    AlbumDetailView(albumName: destination.name, accessibilityPrefix: "player.album")
                        .toolbar { ToolbarItem(placement: .topBarLeading) { Button("Done") { album = nil }.accessibilityIdentifier("album.done") } }
                }
            }
        }.tint(Palette.accent).preferredColorScheme(.dark)
    }

    private func trackDetails(_ song: Song) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 7) {
                Text(song.title).font(.title2.weight(.heavy)).lineLimit(2).accessibilityIdentifier("nowPlaying.title")
                Text(song.artist).font(.body).foregroundStyle(.white.opacity(0.65)).lineLimit(1)
            }.frame(maxWidth: .infinity, alignment: .leading)
            Button { Task { await library.favourite(song) } } label: {
                Image(systemName: song.isFavourite ? "heart.fill" : "heart").font(.title2).foregroundStyle(song.isFavourite ? Palette.accent : .white).frame(width: 44, height: 44)
            }.accessibilityLabel(song.isFavourite ? "Remove favourite" : "Add favourite")
        }
    }

    private var transport: some View {
        HStack(spacing: 0) {
            Button { Task { await player.toggleShuffle() } } label: { Image(systemName: "shuffle").font(.title3).frame(maxWidth: .infinity, minHeight: 48).foregroundStyle(player.queue.shuffle ? Palette.accent : .white.opacity(0.65)) }.accessibilityLabel(player.queue.shuffle ? "Shuffle on" : "Shuffle off")
            Button { Task { await player.previous() } } label: { Image(systemName: "backward.end.fill").font(.system(size: 29)).frame(maxWidth: .infinity, minHeight: 54) }.accessibilityLabel("Previous song")
            Button { Task { await player.toggle() } } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").font(.system(size: 29, weight: .semibold)).foregroundStyle(Palette.onAccent).frame(width: 74, height: 74).background(Palette.accent, in: Circle()).shadow(color: .black.opacity(0.15), radius: 15, y: 6)
            }.accessibilityLabel(player.isPlaying ? "Pause" : "Play").accessibilityIdentifier("nowPlaying.playPause")
            Button { Task { await player.next() } } label: { Image(systemName: "forward.end.fill").font(.system(size: 29)).frame(maxWidth: .infinity, minHeight: 54) }.accessibilityLabel("Next song").accessibilityIdentifier("nowPlaying.next")
            Button { Task { await player.cycleRepeat() } } label: { Image(systemName: player.queue.repeatMode.symbol).font(.title3).frame(maxWidth: .infinity, minHeight: 48).foregroundStyle(player.queue.repeatMode != .off ? Palette.accent : .white.opacity(0.65)) }.accessibilityLabel("Repeat \(player.queue.repeatMode.rawValue)")
        }
    }
}

private struct PlaybackTimeline: View {
    @EnvironmentObject private var player: PlaybackService
    @State private var scrubbing = false
    @State private var value: Double = 0
    var body: some View {
        VStack(spacing: 0) {
            Slider(value: Binding(get: { scrubbing ? value : min(player.position, max(player.duration, 1)) }, set: { value = $0 }), in: 0...max(player.duration, 1)) { editing in
                scrubbing = editing
                if !editing { player.seek(value) }
            }.tint(Palette.accent).accessibilityLabel("Playback position").accessibilityValue(player.position.clock)
            HStack { Text((scrubbing ? value : player.position).clock); Spacer(); Text("−" + max(0, player.duration - (scrubbing ? value : player.position)).clock) }
                .font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.6))
        }
    }
}

struct RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = .white; view.activeTintColor = UIColor(Palette.accent); view.prioritizesVideoDevices = false
        return view
    }
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) { uiView.activeTintColor = UIColor(Palette.accent) }
}

struct QueueView: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var player: PlaybackService
    @Environment(\.dismiss) private var dismiss
    @State private var saving = false
    @State private var queueName = ""
    @State private var editingQueue = false
    private var moveDiagnostics: String {
        #if DEBUG
        return player.lastQueueMoveDebug
        #else
        return ""
        #endif
    }
    var body: some View {
        NavigationStack {
            QueueTrackList(queue: player.queue, currentSong: player.currentSong, revision: library.revision, editing: editingQueue, moveDiagnostics: moveDiagnostics,
                           save: { saving = true }, clear: { player.clearManualQueue() },
                           remove: { player.deleteQueueEntries($0) },
                           move: { player.moveUpcoming(entryIDs: $0, before: $1, manual: $2) },
                           jump: { id in Task { await player.jump(to: id) } })
                .equatable()
                .alert("Save queue", isPresented: $saving) {
                    TextField("Name", text: $queueName)
                    Button("Save") { Task {
                        let name = queueName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !name.isEmpty else { return }
                        await library.savePlaylists(library.playlists + [Playlist(name: name, songIDs: player.queue.manualEntries.map(\.songID))])
                    } }
                    Button("Cancel", role: .cancel) { }
                }
                .navigationTitle("Queue").toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(editingQueue ? "Finish editing" : "Edit") { editingQueue.toggle() }
                            .accessibilityIdentifier("queue.edit")
                    }
                    ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } }
                }
        }
    }
}

/// Keep clock updates out of the editable List. The two sections share only
/// playback priority; edits are scoped to their own stable entry identities.
private struct QueueTrackList: View, Equatable {
    let queue: PlaybackQueue
    let currentSong: Song?
    let revision: Int
    let editing: Bool
    let moveDiagnostics: String
    let save: () -> Void
    let clear: () -> Void
    let remove: (Set<String>) -> Void
    let move: ([String], String?, Bool) -> Void
    let jump: (String) -> Void

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.queue.entries == rhs.queue.entries && lhs.queue.currentID == rhs.queue.currentID &&
        lhs.queue.source == rhs.queue.source && lhs.queue.playNextEntryIDs == rhs.queue.playNextEntryIDs &&
        lhs.currentSong == rhs.currentSong && lhs.revision == rhs.revision && lhs.editing == rhs.editing && lhs.moveDiagnostics == rhs.moveDiagnostics
    }

    var body: some View {
        List {
            if let song = currentSong {
                Section("Now playing") {
                    HStack(spacing: 12) {
                        ArtworkView(song: song, size: 48)
                        VStack(alignment: .leading, spacing: 4) { Text(song.title).font(.headline); Text(song.artist).font(.subheadline).foregroundStyle(.secondary) }
                    }
                }
            }
            Section {
                if queue.manualEntries.isEmpty {
                    Text("Queue empty").foregroundStyle(.secondary).accessibilityIdentifier("queue.empty")
                }
                ForEach(queue.manualEntries) { entry in
                    QueueSongRow(entry: entry, isCurrent: false, revision: revision, manual: true) { jump(entry.id) }
                        .listRowBackground(Color.white.opacity(0.05)).listRowSeparator(.hidden)
                }
                .onDelete { offsets in remove(Set(offsets.compactMap { queue.manualEntries.indices.contains($0) ? queue.manualEntries[$0].id : nil })) }
                .onMove { offsets, destination in moveRows(queue.manualEntries, from: offsets, to: destination, manual: true) }
                Button("Save as playlist", systemImage: "square.and.arrow.down", action: save).disabled(queue.manualEntries.isEmpty)
            } header: {
                HStack {
                    Text("Queue")
                    Spacer()
                    Button("Clear queue", action: clear).textCase(nil).disabled(queue.manualEntries.isEmpty)
                        .accessibilityIdentifier("queue.clear")
                }
            } footer: {
                Text("\(queue.manualEntries.count) \(queue.manualEntries.count == 1 ? "track" : "tracks")")
                    .accessibilityIdentifier("queue.count")
            }
            if !queue.sourceEntries.isEmpty {
                Section {
                    ForEach(queue.sourceEntries) { entry in
                        QueueSongRow(entry: entry, isCurrent: false, revision: revision, manual: false) { jump(entry.id) }
                            .listRowBackground(Color.white.opacity(0.05)).listRowSeparator(.hidden)
                    }
                    .onDelete { offsets in remove(Set(offsets.compactMap { queue.sourceEntries.indices.contains($0) ? queue.sourceEntries[$0].id : nil })) }
                    .onMove { offsets, destination in moveRows(queue.sourceEntries, from: offsets, to: destination, manual: false) }
                } header: {
                    Text(queue.source?.heading ?? "Playing next from your library").textCase(nil)
                        .accessibilityIdentifier("queue.source")
                }
            }
        }
        .accessibilityIdentifier("queue.list")
        .accessibilityValue(moveDiagnostics)
        .environment(\.editMode, .constant(editing ? .active : .inactive))
        .scrollContentBackground(.hidden)
        .background { ArtworkBackdrop(song: currentSong, strength: 0.45).ignoresSafeArea() }
    }

    private func moveRows(_ rows: [QueueEntry], from offsets: IndexSet, to destination: Int, manual: Bool) {
        let selected = offsets.compactMap { rows.indices.contains($0) ? rows[$0].id : nil }
        let remaining = rows.enumerated().filter { !offsets.contains($0.offset) }.map(\.element)
        let insertion = destination - offsets.filter { $0 < destination }.count
        let before = remaining.indices.contains(insertion) ? remaining[insertion].id : nil
        move(selected, before, manual)
    }
}

private struct QueueSongRow: View {
    @EnvironmentObject private var library: LibraryModel
    let entry: QueueEntry
    let isCurrent: Bool
    let revision: Int
    let manual: Bool
    let select: () -> Void
    @State private var song: Song?
    var body: some View {
        Button(action: select) {
            HStack(spacing: 12) {
                ArtworkView(song: song, size: 48)
                VStack(alignment: .leading, spacing: 5) { Text(song?.title ?? "Loading...").font(.subheadline.bold()).lineLimit(1); Text(song?.artist ?? "").font(.caption).foregroundStyle(Palette.muted).lineLimit(1) }
                Spacer()
                if isCurrent { Image(systemName: "waveform").foregroundStyle(Palette.accent) }
            }.padding(.vertical, 6)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("queue.\(manual ? "manual" : "source").entry.\(entry.id)")
        .accessibilityLabel(song?.title ?? "Loading")
        .accessibilityValue(isCurrent ? "Now playing" : "Queued")
        .task(id: "\(entry.songID)|\(revision)") { do { song = try await library.db.song(entry.songID) } catch { library.errorMessage = error.localizedDescription } }
    }
}
