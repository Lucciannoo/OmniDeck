import AVFoundation
import Carbon.HIToolbox
import ScreenCaptureKit
import SwiftUI

// Register only our own shortcut while the stream is active. No keyboard monitor
// or Accessibility permission is needed.
@MainActor private final class CaptureShortcut {
    private var registration: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private let action: () -> Void
    private nonisolated static let keyID = EventHotKeyID(signature: 0x51434c50, id: 1)

    init?(key: CaptureSaveKey, action: @escaping () -> Void) {
        guard let code = key.code else { return nil }
        self.action = action
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let target = GetApplicationEventTarget()
        let status = InstallEventHandler(target, { _, event, context in
            var id = EventHotKeyID()
            guard let event, let context,
                  GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                    nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
                  id.signature == CaptureShortcut.keyID.signature, id.id == CaptureShortcut.keyID.id else {
                return OSStatus(eventNotHandledErr)
            }
            let shortcut = Unmanaged<CaptureShortcut>.fromOpaque(context).takeUnretainedValue()
            DispatchQueue.main.async { [weak shortcut] in shortcut?.action() }
            return noErr
        }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
        guard status == noErr,
              RegisterEventHotKey(code, UInt32(controlKey | optionKey | cmdKey),
                                  Self.keyID, target, 0, &registration) == noErr else { return nil }
    }

    isolated deinit {
        if let registration { UnregisterEventHotKey(registration) }
        if let handler { RemoveEventHandler(handler) }
    }
}

// Only immutable callbacks cross the ScreenCaptureKit delegate boundary.
// Framework objects stay on the callback's thread.
private final class CaptureCallbacks: NSObject, SCStreamDelegate, SCRecordingOutputDelegate, Sendable {
    private let stopped: @MainActor @Sendable (Error) -> Void
    private let finished: @MainActor @Sendable (Error?) -> Void

    init(stopped: @escaping @MainActor @Sendable (Error) -> Void,
         finished: @escaping @MainActor @Sendable (Error?) -> Void) {
        self.stopped = stopped
        self.finished = finished
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        let callback = stopped
        Task { @MainActor in callback(error) }
    }

    func recordingOutputDidFinishRecording(_ recordingOutput: SCRecordingOutput) {
        let callback = finished
        Task { @MainActor in callback(nil) }
    }

    func recordingOutput(_ recordingOutput: SCRecordingOutput, didFailWithError error: Error) {
        let callback = finished
        Task { @MainActor in callback(error) }
    }
}

struct CapturePanel: View {
    let id: String
    @StateObject private var capture = CaptureController()
    @State private var options = CaptureSettings()
    @AppStorage("capture.saveShortcut.v1") private var saveKey = CaptureSaveKey.s

    private var replay: Bool { id == "clipping" }
    private var longReplay: Bool { replay && options.longReplay }
    // Preserve the shorter history's settings when switching to two minutes.
    private var frameRate: Binding<Int> {
        Binding(get: { replay ? options.replayFrameRate : options.fps }, set: { options.fps = $0 })
    }

    @MainActor static func prepareForQuit() async {
        await CaptureController.prepareForQuit()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            GroupBox {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 20) {
                        Picker("Source", selection: $options.window) {
                            Text("Display").tag(false)
                            Text("Window").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .frame(maxWidth: 340, alignment: .leading)
                        Spacer()
                        Toggle("Show pointer", isOn: $options.cursor)
                    }
                    Divider()
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 12) {
                        GridRow {
                            Text("Max edge")
                            if longReplay {
                                Text("\(CaptureSettings.longEdge) px")
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            } else {
                                Picker("Maximum long edge", selection: $options.maxEdge) {
                                    ForEach(replay ? [1280, 1920, 2560] : [1280, 1920, 2560, 3840], id: \.self) {
                                        Text("\($0) px").tag($0)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            Text("Frame rate")
                            Picker("Frame rate", selection: frameRate) {
                                ForEach(longReplay ? [24, 30] : [24, 30, 60], id: \.self) { Text("Up to \($0) fps").tag($0) }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        GridRow {
                            Text("Audio")
                            Picker("Audio", selection: $options.audio) {
                                ForEach(CaptureAudio.allCases, id: \.self) {
                                    Text(QLanguage.label($0.rawValue)).tag($0)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            if replay {
                                Text("History")
                                Picker("History", selection: $options.history) {
                                    ForEach(CaptureSettings.replayHistories, id: \.self) { duration in
                                        if duration == CaptureSettings.longHistory {
                                            Text("Up to 2 minutes").tag(duration)
                                        } else {
                                            Text("\(duration) seconds").tag(duration)
                                        }
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            } else {
                                Text("Stop after")
                                Picker("Stop after", selection: $options.limitMinutes) {
                                    Text("Manual stop").tag(0)
                                    ForEach([1, 5, 15, 30, 60, 120], id: \.self) { Text("\($0) min").tag($0) }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        GridRow {
                            Text("Shortcut")
                            Picker("Keyboard shortcut", selection: $saveKey) {
                                ForEach(CaptureSaveKey.allCases, id: \.self) { key in
                                    if let chord = key.chord {
                                        Text(verbatim: chord)
                                            .accessibilityLabel("Control, Option, Command and \(key.rawValue)")
                                            .tag(key)
                                    } else {
                                        Text("Off").tag(key)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Text(replay ? "Save clip" : "Stop and save")
                                .gridCellColumns(2)
                                .foregroundStyle(MacInk.hint)
                        }
                    }
                    .labelsHidden()
                }
                .padding(8)
            }
            .disabled(capture.phase != .idle || capture.saving)

            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        if capture.phase == .running {
                            Image(systemName: replay ? "clock.arrow.circlepath" : "record.circle.fill")
                                .foregroundStyle(replay ? MacInk.accent : .problem)
                            if replay {
                                Text("Buffering  \(capture.buffered) of \(options.history) s").monospacedDigit()
                            } else {
                                Text("Recording")
                                Text(capture.started, style: .timer).monospacedDigit()
                            }
                        } else {
                            if capture.phase != .idle || capture.saving {
                                ProgressView().controlSize(.small)
                            }
                            Text(capture.saving ? String(localized: "Saving clip…") : QLanguage.label(capture.phase.rawValue))
                        }
                        Spacer()
                        buttons
                    }
                    .font(.headline)
                    if replay && capture.phase == .running {
                        ProgressView(value: Double(capture.buffered), total: Double(options.history))
                            .accessibilityLabel("Replay buffer")
                    }
                    if capture.phase == .running {
                        if let chord = capture.requestedShortcut {
                            if capture.shortcutAvailable {
                                Label(replay ? "Press \(chord) in any app to save a clip." : "Press \(chord) in any app to stop and save.",
                                      systemImage: "keyboard")
                            } else {
                                Text("The global shortcut is unavailable. Use the controls here.")
                            }
                        }
                        Text(replay
                             ? "Leaving this tool stops capture and clears unsaved history."
                             : "Leaving this tool stops and saves the recording.")
                            .foregroundStyle(MacInk.hint)
                    } else if capture.phase == .idle {
                        Text(replay
                             ? "Choose a source in the macOS picker. Save a clip at any time. Buffering continues until you stop."
                             : "Choose a source in the macOS picker. Recording begins after you select it and grant any requested access.")
                            .foregroundStyle(MacInk.hint)
                    }
                    if replay {
                        Text(longReplay
                             ? "The two-minute option supports up to 30 fps and 1280 × 720 for widescreen video. Fast motion or high-rate audio can shorten the clip."
                             : "Clips start on a keyframe. The available history can be shorter when the memory buffer fills.")
                            .font(.callout).foregroundStyle(MacInk.hint)
                    }
                    HStack {
                        Image(systemName: "folder")
                        Text(Q.outputDirectory.path)
                            .truncationMode(.middle).lineLimit(1)
                        Spacer()
                        Text("MP4 · H.264")
                    }
                    .foregroundStyle(MacInk.hint).font(.callout)
                    if !replay {
                        Button("Open output folder in Finder") {
                            capture.openOutputFolder()
                        }
                    }
                }
                .padding(8)
            }
            if let message = capture.message {
                Label {
                    Text(message).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.triangle").foregroundStyle(MacInk.warning)
                }
            }
            if !replay, capture.phase == .idle { CaptureRecovery(kind: .screen) }
            if let url = capture.saved { ResultFile(url: url) }
        }
        .onChange(of: id) { _, _ in
            capture.stop()
        }
        .onDisappear {
            capture.stop()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            capture.stop()
        }
    }

    @ViewBuilder private var buttons: some View {
        switch capture.phase {
        case .idle:
            Button {
                var selection = options
                selection.saveKey = saveKey
                capture.select(selection, replay: replay)
            } label: {
                Label(replay ? "Start buffering" : "Start recording",
                      systemImage: replay ? "clock.arrow.circlepath" : "record.circle")
            }
            .buttonStyle(.borderedProminent).disabled(capture.saving)
        case .picking, .starting:
            Button("Cancel") { capture.stop() }
        case .running:
            if replay {
                Button("Stop") { capture.stop() }
                Button(capture.saving ? "Saving…" : "Save clip") { capture.saveClip() }
                    .buttonStyle(.borderedProminent).disabled(capture.saving || capture.buffered == 0)
            } else {
                Button("Stop and save") { capture.stop() }.buttonStyle(.borderedProminent)
            }
        case .stopping:
            EmptyView()
        }
    }
}

@MainActor
private final class CaptureController: NSObject, ObservableObject {
    enum Phase: String {
        case idle = "Ready"
        case picking = "Choose a source in macOS"
        case starting = "Starting capture…"
        case running = "Capturing"
        case stopping = "Finishing capture…"
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var started = Date()
    @Published private(set) var buffered = 0
    @Published private(set) var saving = false
    @Published private(set) var message: String?
    @Published private(set) var saved: URL?
    var shortcutAvailable: Bool { shortcut != nil }
    var requestedShortcut: String? { settings.saveKey.chord }

    private var settings = CaptureSettings()
    private var replay = false
    private var generation = UUID()
    private var startup: Task<Void, Never>?
    private var limit: Task<Void, Never>?
    private var shortcut: CaptureShortcut?
    private var indicator: NSStatusItem?
    private var stream: SCStream?
    private var callbacks: CaptureCallbacks?
    private var startRequested = false
    private var streamRunning = false
    private var recording: SCRecordingOutput?
    private var movie: CaptureRecording?
    private var buffer: CaptureReplay?
    private var stoppedExternally = false

    // The picker and global key are app-wide. Retain the active operation
    // through panel changes and defer a normal quit until the file is closed.
    private static var active: CaptureController?
    private var sourcePicker: QSourcePicker?
    private var pendingQuit: CheckedContinuation<Void, Never>?

    private lazy var lifetime = CaptureLifetime(notifications: NSWorkspace.shared.notificationCenter)

    func openOutputFolder() {
        if !NSWorkspace.shared.open(Q.outputDirectory) {
            message = String(localized: "Could not open the output folder. Choose an output folder in Settings.")
        }
    }

    // The delegate starts this once, in parallel with file and audio cleanup.
    static func prepareForQuit() async {
        guard let active else { return }
        await withCheckedContinuation { continuation in
            active.pendingQuit = continuation
            active.stop()
        }
    }

    private func releaseIfFinished() {
        guard phase == .idle, !saving, Self.active === self else { return }
        Self.active = nil
        pendingQuit?.resume()
        pendingQuit = nil
    }

    // Keep a visible Stop control outside the panel from the moment the stream
    // starts until shutdown finishes, including while its window is closing.
    private func markCapture() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        indicator = item
        let label = replay ? String(localized: "Stop OmniDeck replay buffering") : String(localized: "Stop and save the OmniDeck recording")
        item.button?.image = NSImage(systemSymbolName: replay ? "clock.arrow.circlepath" : "record.circle.fill",
                                     accessibilityDescription: label)
        item.button?.imagePosition = .imageLeading
        item.button?.title = replay ? " Clips" : " REC"
        item.button?.toolTip = label
        item.button?.setAccessibilityLabel(label)
        item.button?.target = self
        item.button?.action = #selector(stopFromMenu)
    }

    @objc private func stopFromMenu() { stop() }
    @objc private func hostWillClose(_ notification: Notification) { stop() }

    func select(_ settings: CaptureSettings, replay: Bool) {
        guard phase == .idle, !saving else { return }
        guard Self.active == nil else {
            message = String(localized: "Another screen capture is still active or saving. Try again when it finishes.")
            return
        }
        Self.active = self
        if let host = NSApp.mainWindow ?? NSApp.keyWindow {
            NotificationCenter.default.addObserver(self, selector: #selector(hostWillClose(_:)),
                                                   name: NSWindow.willCloseNotification, object: host)
        }
        self.settings = settings
        self.replay = replay
        generation = lifetime.begin { [weak self] in self?.stopForInactiveSession() }
        message = nil
        saved = nil
        phase = .picking
        do {
            sourcePicker = try QSourcePicker(settings.window ? .window : .display) { [weak self] result in
                guard let self, self.phase == .picking else { return }
                switch result {
                case .success(let filter?):
                    self.phase = .starting
                    let token = self.generation
                    self.startup = Task { await self.start(filter, token: token) }
                case .success(nil): self.stop()
                case .failure(let error):
                    self.message = CaptureSettings.message(for: error)
                    self.stop()
                }
            }
        } catch {
            message = CaptureSettings.message(for: error)
            stop()
        }
    }

    private func start(_ filter: SCContentFilter, token: UUID) async {
        do {
            try lifetime.check(token)
            try await settings.authorizeAudio {
                guard (try? self.lifetime.check(token)) != nil else { return false }
                return await AVCaptureDevice.requestAccess(for: .audio)
            }
            try lifetime.check(token)
            let config = try settings.configuration(for: filter, replay: replay)
            // The framework calls these delegates off the main actor. Each
            // session gets its own immutable callbacks and a generation check.
            let callbacks = CaptureCallbacks(stopped: { [weak self] error in
                guard let self, self.generation == token, self.stream != nil else { return }
                self.stoppedExternally = true
                if self.phase != .stopping, (error as? SCStreamError)?.code != .userStopped {
                    self.message = CaptureSettings.message(for: error)
                }
                self.stop()
            }, finished: { [weak self] error in
                guard let self, self.generation == token, self.recording != nil,
                      let movie = self.movie, !movie.finished else { return }
                movie.complete(error: error)
                self.stop()
            })
            self.callbacks = callbacks
            let stream = SCStream(filter: filter, configuration: config, delegate: callbacks)
            self.stream = stream
            if replay {
                let current = generation
                let options = self.settings
                let width = config.width, height = config.height
                let progress: @Sendable (Int) -> Void = { [weak self] seconds in
                    Task { @MainActor in
                        guard let self, self.generation == current, self.phase == .running else { return }
                        self.buffered = seconds
                    }
                }
                let failed: @Sendable (String) -> Void = { [weak self] reason in
                    Task { @MainActor in
                        guard let self, self.generation == current, self.phase != .idle else { return }
                        self.message = reason
                        self.stop()
                    }
                }
                let buffer = try await Task.detached(priority: .userInitiated) {
                    try CaptureReplay(width: width, height: height, settings: options, progress: progress, failed: failed)
                }.value
                self.buffer = buffer
                try lifetime.check(token)
                try stream.addStreamOutput(buffer, type: .screen, sampleHandlerQueue: buffer.queue)
                if settings.audio.usesSystem {
                    try stream.addStreamOutput(buffer, type: .audio, sampleHandlerQueue: buffer.queue)
                }
                if settings.audio.usesMicrophone {
                    try stream.addStreamOutput(buffer, type: .microphone, sampleHandlerQueue: buffer.queue)
                }
            } else {
                let file = try await CaptureRecording.prepare(in: Q.outputDirectory)
                try lifetime.check(token)
                movie = file
                let output = SCRecordingOutput(configuration: file.configuration, delegate: callbacks)
                recording = output
                try stream.addRecordingOutput(output)
            }
            try lifetime.check(token)
            markCapture()
            startRequested = true
            try await stream.startCapture()
            // A start request can complete after the session became inactive.
            // Stop the stream in cleanup without publishing an unconfirmed movie.
            try lifetime.check(token)
            streamRunning = true
            movie?.markStarted()
            started = Date()
            shortcut = CaptureShortcut(key: settings.saveKey) { [weak self] in
                guard let self, self.phase == .running else { return }
                if self.replay { self.saveClip() } else { self.stop() }
            }
            phase = .running
            if !replay, settings.limitMinutes > 0 {
                let minutes = settings.limitMinutes
                limit = Task { [weak self] in
                    try? await Task.sleep(for: .seconds(minutes * 60))
                    if !Task.isCancelled { self?.stop() }
                }
            }
        } catch {
            if !Task.isCancelled, !(error is CancellationError) { message = CaptureSettings.message(for: error) }
            stop()
        }
    }

    func saveClip() {
        guard phase == .running, let buffer, !saving, buffered > 0 else { return }
        saving = true
        message = nil
        Task {
            defer {
                saving = false
                releaseIfFinished()
            }
            do {
                let snapshot = try await buffer.snapshot()
                saved = try await snapshot.save(in: Q.outputDirectory)
                if settings.audio.usesSystem && snapshot.audio.isEmpty ||
                    settings.audio.usesMicrophone && snapshot.microphone.isEmpty {
                    message = String(localized: "Clip saved. One or more selected audio sources supplied no samples.")
                }
            } catch {
                message = error.localizedDescription
            }
        }
    }

    private func stopForInactiveSession() {
        guard phase != .idle, phase != .stopping else { return }
        message = String(localized: "Capture stopped when the Mac or display went to sleep or the session became inactive. Start it again when ready.")
        stop()
    }

    func stop() {
        guard phase != .idle, phase != .stopping else { return }
        let starting = phase == .starting
        lifetime.end()
        movie?.markStopped()
        phase = .stopping
        limit?.cancel()
        limit = nil
        shortcut = nil
        startup?.cancel()
        NotificationCenter.default.removeObserver(self, name: NSWindow.willCloseNotification, object: nil)
        indicator?.button?.title = " " + String(localized: "Stopping…")
        indicator?.button?.isEnabled = false
        buffer?.freeze()
        sourcePicker?.close()
        sourcePicker = nil
        // Keep the delegate alive through file finalization, even after the panel disappears.
        Task { [self] in
            // ScreenCaptureKit may still be completing startCapture. Ask it to
            // stop now, then retry normal cleanup once the start call settles.
            if starting, let stream, startRequested, !stoppedExternally {
                try? await stream.stopCapture()
            }
            await startup?.value
            startup = nil
            let wasRecording = streamRunning && recording != nil
            if let stream, startRequested, !stoppedExternally {
                // Detach sinks independently of stopCapture so an OS stop error
                // cannot keep appending to a file or filling the replay buffer.
                if let recording, movie?.finished == false { try? stream.removeRecordingOutput(recording) }
                if let buffer {
                    try? stream.removeStreamOutput(buffer, type: .screen)
                    if settings.audio.usesSystem { try? stream.removeStreamOutput(buffer, type: .audio) }
                    if settings.audio.usesMicrophone { try? stream.removeStreamOutput(buffer, type: .microphone) }
                }
                do { try await stream.stopCapture() }
                catch {
                    if !stoppedExternally, (error as? SCStreamError)?.code != .attemptToStopStreamState {
                        do { try await stream.stopCapture() }
                        catch { if message == nil { message = error.localizedDescription } }
                    }
                }
            }
            startRequested = false
            streamRunning = false
            stoppedExternally = false
            await buffer?.close()
            buffer = nil
            if let movie, wasRecording {
                do {
                    saved = try await movie.finalize(started: wasRecording)
                    if let warning = movie.warning { message = warning }
                } catch {
                    if message == nil { message = CaptureSettings.message(for: error) }
                }
            }
            stream = nil
            callbacks = nil
            if let indicator { NSStatusBar.system.removeStatusItem(indicator) }
            indicator = nil
            recording = nil
            movie = nil
            buffered = 0
            phase = .idle
            releaseIfFinished()
        }
    }
}
