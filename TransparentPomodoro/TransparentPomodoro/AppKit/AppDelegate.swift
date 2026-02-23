import AppKit
import SwiftUI
import Carbon
import Combine

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var floatingWindow: FloatingWindow!
    private var settingsWindowController: NSWindowController?
    private var timerOverlayPanel: NSPanel?
    private var cancellables = Set<AnyCancellable>()
    var fullScreenWindows: [NSWindow] = []

    let viewModel = TimerViewModel()
    private var timerVisible = true
    private var hotKeyRef: EventHotKeyRef?

    // MARK: - applicationDidFinishLaunching

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory) // Hide from Dock & App Switcher

        setupMenuBar()
        setupFloatingWindow()
        registerHotKeys()

        viewModel.$settings
            .map { $0.clickThrough }
            .removeDuplicates()
            .sink { [weak self] clickThrough in
                self?.floatingWindow?.ignoresMouseEvents = clickThrough
            }
            .store(in: &cancellables)

        viewModel.phaseEndedPublisher
            .receive(on: RunLoop.main)
            .sink { [weak self] message in
                self?.showFullScreenMessage(message)
            }
            .store(in: &cancellables)
    }

    func applicationWillTerminate(_ notification: Notification) {
        viewModel.persist()
    }

    private var customMenuPanel: NSPanel?

    // MARK: - Menu Bar

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }
        button.image = NSImage(systemSymbolName: "timer", accessibilityDescription: "Pomodoro")
        button.action = #selector(toggleCustomMenu(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
    }

    @objc private func toggleCustomMenu(_ sender: Any?) {
        if customMenuPanel == nil {
            let menuView = CustomMenuView(
                viewModel: viewModel,
                toggleTimer: { [weak self] in self?.toggleTimer() },
                resetTimer: { [weak self] in self?.resetTimer() },
                skipPhase: { [weak self] in self?.skipPhase() },
                toggleVisibility: { [weak self] in self?.toggleTimerVisibility() },
                openSettings: { [weak self] in self?.openSettings(); self?.customMenuPanel?.orderOut(nil) },
                quitApp: { [weak self] in self?.quitApp() }
            )
            
            let panel = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 240, height: 320),
                styleMask: [.nonactivatingPanel, .borderless],
                backing: .buffered,
                defer: false
            )
            panel.isFloatingPanel = true
            panel.level = .popUpMenu
            panel.collectionBehavior = [.canJoinAllSpaces, .ignoresCycle]
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.isMovableByWindowBackground = true // ✨ Make it movable!
            
            if let button = statusItem.button, let window = button.window {
                let rect = window.convertToScreen(button.frame)
                panel.setFrameTopLeftPoint(NSPoint(x: rect.minX - 180, y: rect.minY - 10))
            }
            
            panel.contentView = NSHostingView(rootView: menuView)
            customMenuPanel = panel
        }
        
        if customMenuPanel?.isVisible == true {
            customMenuPanel?.orderOut(nil)
        } else {
            customMenuPanel?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func setupFloatingWindow() {
        let timerView = DraggableTimerView(viewModel: viewModel)
        let hosting = NSHostingView(rootView: timerView)
        hosting.frame = NSScreen.main?.frame ?? .zero

        floatingWindow = FloatingWindow(contentView: hosting)
        floatingWindow.makeKeyAndOrderFront(nil)
        updateClickThrough()
    }

    func updateClickThrough() {
        floatingWindow.ignoresMouseEvents = viewModel.settings.clickThrough
    }

    // MARK: - Menu Actions

    @objc func toggleTimer() {
        viewModel.toggleTimer()
    }

    @objc func resetTimer() {
        viewModel.resetTimer()
    }

    @objc func skipPhase() {
        viewModel.skipPhase()
    }

    @objc func toggleTimerVisibility() {
        timerVisible.toggle()
        if timerVisible {
            floatingWindow.makeKeyAndOrderFront(nil)
        } else {
            floatingWindow.orderOut(nil)
        }
    }

    @objc func openSettings() {
        if settingsWindowController == nil {
            let settingsView = SettingsView(viewModel: viewModel)
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 420, height: 640),
                styleMask: [.titled, .closable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            window.title = "Settings"
            window.center()
            window.isReleasedWhenClosed = false
            // Explicitly set level higher than .floating to stay on top
            window.level = NSWindow.Level(rawValue: Int(NSWindow.Level.floating.rawValue) + 1)
            window.contentView = NSHostingView(rootView: settingsView)
            settingsWindowController = NSWindowController(window: window)
        }
        
        if let win = settingsWindowController?.window {
            win.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func quitApp() {
        viewModel.persist()
        NSApp.terminate(nil)
    }

    // MARK: - Global Hot Keys (Carbon)

    private func registerHotKeys() {
        // ⌘⌥P  – toggle
        registerHotKey(keyCode: UInt32(kVK_ANSI_P), modifiers: UInt32(cmdKey | optionKey), id: 1) { [weak self] in self?.toggleTimer() }
        // ⌘⌥R  – reset
        registerHotKey(keyCode: UInt32(kVK_ANSI_R), modifiers: UInt32(cmdKey | optionKey), id: 2) { [weak self] in self?.resetTimer() }
        // ⌘⌥S  – skip
        registerHotKey(keyCode: UInt32(kVK_ANSI_S), modifiers: UInt32(cmdKey | optionKey), id: 3) { [weak self] in self?.skipPhase() }
    }

    private var hotKeyHandlers: [UInt32: () -> Void] = [:]
    private var hotKeyRefs: [EventHotKeyRef?] = []

    private func registerHotKey(keyCode: UInt32, modifiers: UInt32, id: UInt32, handler: @escaping () -> Void) {
        hotKeyHandlers[id] = handler
        var hotKeyID = EventHotKeyID()
        hotKeyID.signature = OSType(0x504D4441) // "PMDA"
        hotKeyID.id = id
        var ref: EventHotKeyRef?
        RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &ref)
        hotKeyRefs.append(ref)
        if id == 1 { installCarbonEventHandler() }
    }

    private var carbonEventHandlerRef: EventHandlerRef?

    private func installCarbonEventHandler() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { (_, event, userData) -> OSStatus in
            guard let event = event, let userData = userData else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
            let delegate = Unmanaged<AppDelegate>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async { delegate.hotKeyHandlers[hotKeyID.id]?() }
            return noErr
        }, 1, &eventType, Unmanaged.passUnretained(self).toOpaque(), &carbonEventHandlerRef)
    }
}

// MARK: - Custom Menu View

private struct CustomMenuView: View {
    @ObservedObject var viewModel: TimerViewModel
    let toggleTimer: () -> Void
    let resetTimer: () -> Void
    let skipPhase: () -> Void
    let toggleVisibility: () -> Void
    let openSettings: () -> Void
    let quitApp: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            MenuHeaderView(viewModel: viewModel)
            
            Divider().padding(.vertical, 4)
            
            MenuButton(title: "▶  Start / Pause", shortcut: "⌘⌥P", action: toggleTimer)
            MenuButton(title: "↺  Reset", shortcut: "⌘⌥R", action: resetTimer)
            MenuButton(title: "⏭  Skip Phase", shortcut: "⌘⌥S", action: skipPhase)
            
            Divider().padding(.vertical, 4)
            
            MenuButton(title: "Show / Hide Timer", shortcut: "", action: toggleVisibility)
            
            Divider().padding(.vertical, 4)
            
            MenuButton(title: "⚙  Settings…", shortcut: "", action: openSettings)
            
            Divider().padding(.vertical, 4)
            
            MenuButton(title: "Quit", shortcut: "", action: quitApp)
        }
        .padding(.vertical, 8)
        .frame(width: 240)
        .background(VisualEffectView(material: .menu, blendingMode: .behindWindow))
        .cornerRadius(8)
    }
}

private struct MenuButton: View {
    let title: String
    let shortcut: String
    let action: () -> Void
    @State private var isHovered = false
    
    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                Spacer()
                if !shortcut.isEmpty {
                    Text(shortcut).foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .background(isHovered ? Color.accentColor : Color.clear)
        .foregroundColor(isHovered ? .white : .primary)
        .onHover { hovered in isHovered = hovered }
    }
}

private struct VisualEffectView: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

// MARK: - Menu Header

private struct MenuHeaderView: View {
    @ObservedObject var viewModel: TimerViewModel
    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .stroke(viewModel.timerColor.opacity(0.2), lineWidth: 3)
                Circle()
                    .trim(from: 0, to: CGFloat(viewModel.progress))
                    .stroke(viewModel.timerColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.formattedTime())
                    .font(.system(.title3, design: .monospaced).bold())
                Text("\(viewModel.phaseLabel) · Cycle \(viewModel.session.currentCycle + 1)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}

// MARK: - Full Screen Message
extension AppDelegate {
    func showFullScreenMessage(_ message: String) {
        closeFullScreenMessages()

        for screen in NSScreen.screens {
            let window = NSWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            window.setFrameOrigin(screen.frame.origin)
            window.level = .screenSaver
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = false
            window.ignoresMouseEvents = false
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]

            let contentView = FullScreenMessageView(message: message, color: viewModel.timerColor) { [weak self] in
                self?.closeFullScreenMessages()
            }
            window.contentView = NSHostingView(rootView: contentView)
            
            window.makeKeyAndOrderFront(nil)
            fullScreenWindows.append(window)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func closeFullScreenMessages() {
        for window in fullScreenWindows {
            window.orderOut(nil)
        }
        fullScreenWindows.removeAll()
    }
}

struct FullScreenMessageView: View {
    let message: String
    let color: Color
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.8)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation {
                        onClose()
                    }
                }

            VStack(spacing: 30) {
                Text(message)
                    .font(.system(size: 80, weight: .bold, design: .rounded))
                    .foregroundColor(color)
                    .multilineTextAlignment(.center)
                    .lineLimit(nil)
                    .shadow(color: color.opacity(0.5), radius: 20, x: 0, y: 10)
                
                Text("(Click anywhere to dismiss)")
                    .font(.title2)
                    .foregroundColor(.white.opacity(0.6))
            }
            .padding(40)
            .onTapGesture {
                withAnimation {
                    onClose()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
