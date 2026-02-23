import SwiftUI

struct SettingsView: View {
    @ObservedObject var viewModel: TimerViewModel
    @Environment(\.dismiss) var dismiss

    @State private var workMinutes: Double = 25
    @State private var shortBreakMinutes: Double = 5
    @State private var longBreakMinutes: Double = 15
    @State private var cycles: Double = 4

    @State private var timerSize: Double = 80
    @State private var transparency: Double = 85
    @State private var timerColorRed: Double = 0.5
    @State private var timerColorGreen: Double = 0.9
    @State private var timerColorBlue: Double = 0.6
    
    @State private var clickThrough: Bool = false
    @State private var soundEnabled: Bool = true
    @State private var autoStartBreak: Bool = false
    @State private var autoStartWork: Bool = false

    @State private var showFullScreenMessage: Bool = true
    @State private var workEndMessage: String = ""
    @State private var shortBreakEndMessage: String = ""
    @State private var longBreakEndMessage: String = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Header
                HStack {
                    Image(systemName: "timer").font(.title2).foregroundColor(.accentColor)
                    Text("Transparent Pomodoro").font(.title2.bold())
                    Spacer()
                    Button("Done") { applyAndDismiss() }
                        .buttonStyle(.borderedProminent)
                }
                .padding(.bottom, 4)

                Divider()

                // Timer Durations
                GroupBox {
                    VStack(alignment: .leading, spacing: 14) {
                        Label("Timer Durations", systemImage: "clock").font(.headline)
                        SliderRow(label: "Work", value: $workMinutes, range: 1...90, unit: "min")
                        SliderRow(label: "Short Break", value: $shortBreakMinutes, range: 1...30, unit: "min")
                        SliderRow(label: "Long Break", value: $longBreakMinutes, range: 5...60, unit: "min")
                        SliderRow(label: "Cycles before long break", value: $cycles, range: 1...8, unit: "")
                    }
                    .padding(6)
                }

                // Auto-start
                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Auto Start", systemImage: "arrow.clockwise").font(.headline)
                        Toggle("Auto-start break after work", isOn: $autoStartBreak)
                        Toggle("Auto-start work after break", isOn: $autoStartWork)
                    }
                    .padding(6)
                }

                // Appearance
                GroupBox {
                    VStack(alignment: .leading, spacing: 14) {
                        Label("Appearance", systemImage: "paintbrush").font(.headline)
                        SliderRow(label: "Timer size", value: $timerSize, range: 40...200, unit: "px")
                        SliderRow(label: "Transparency", value: $transparency, range: 10...100, unit: "%")

                        VStack(alignment: .leading, spacing: 8) {
                            Text("Color").font(.subheadline).foregroundStyle(.secondary)
                            HStack(spacing: 12) {
                                ForEach(colorPresets, id: \.0) { (name, r, g, b) in
                                    Button {
                                        timerColorRed = r; timerColorGreen = g; timerColorBlue = b
                                    } label: {
                                        Circle()
                                            .fill(Color(red: r, green: g, blue: b))
                                            .frame(width: 24, height: 24)
                                            .overlay(Circle().stroke(Color.white, lineWidth: (timerColorRed == r && timerColorGreen == g && timerColorBlue == b) ? 2 : 0))
                                    }
                                    .buttonStyle(.plain)
                                    .help(name)
                                }
                            }
                        }
                    }
                    .padding(6)
                }

                // Messages
                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Full Screen Messages", systemImage: "macwindow").font(.headline)
                        Toggle("Show full screen message on phase end", isOn: $showFullScreenMessage)
                        
                        if showFullScreenMessage {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Work End Message").font(.caption).foregroundStyle(.secondary)
                                TextField("e.g. Work session complete!", text: $workEndMessage)
                                    .textFieldStyle(.roundedBorder)
                                
                                Text("Short Break End Message").font(.caption).foregroundStyle(.secondary)
                                TextField("e.g. Short break over!", text: $shortBreakEndMessage)
                                    .textFieldStyle(.roundedBorder)
                                
                                Text("Long Break End Message").font(.caption).foregroundStyle(.secondary)
                                TextField("e.g. Long break over!", text: $longBreakEndMessage)
                                    .textFieldStyle(.roundedBorder)
                            }
                            .padding(.top, 4)
                        }
                    }
                    .padding(6)
                }

                // Behavior
                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Behavior", systemImage: "hand.point.up.braille").font(.headline)
                        Toggle("Click-through (window ignores clicks)", isOn: $clickThrough)
                        Toggle("Notification sound", isOn: $soundEnabled)
                    }
                    .padding(6)
                }

                // Presets
                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Presets", systemImage: "list.bullet.rectangle").font(.headline)
                        HStack {
                            PresetButton(title: "25/5 Classic") { workMinutes = 25; shortBreakMinutes = 5; longBreakMinutes = 15; cycles = 4 }
                            PresetButton(title: "50/10 Deep") { workMinutes = 50; shortBreakMinutes = 10; longBreakMinutes = 30; cycles = 4 }
                            PresetButton(title: "90/20 Flow") { workMinutes = 90; shortBreakMinutes = 20; longBreakMinutes = 30; cycles = 2 }
                        }
                    }
                    .padding(6)
                }

                // Keyboard Shortcut info
                GroupBox {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Shortcuts", systemImage: "keyboard").font(.headline)
                        ShortcutRow(keys: "⌘ ⌥ P", action: "Start / Pause timer")
                        ShortcutRow(keys: "⌘ ⌥ R", action: "Reset timer")
                        ShortcutRow(keys: "⌘ ⌥ S", action: "Skip phase")
                    }
                    .padding(6)
                }
            }
            .padding(20)
        }
        .frame(width: 420, height: 640)
        .onAppear(perform: loadCurrentValues)
        // Sync back UI changes immediately
        .onChange(of: timerSize) { val in viewModel.settings.timerSize = val }
        .onChange(of: transparency) { val in viewModel.settings.transparency = val / 100 }
        .onChange(of: timerColorRed) { val in viewModel.settings.timerColorRed = val }
        .onChange(of: timerColorGreen) { val in viewModel.settings.timerColorGreen = val }
        .onChange(of: timerColorBlue) { val in viewModel.settings.timerColorBlue = val }
        .onChange(of: clickThrough) { val in viewModel.settings.clickThrough = val }
        .onChange(of: soundEnabled) { val in viewModel.settings.soundEnabled = val }
        .onChange(of: autoStartBreak) { val in viewModel.settings.autoStartBreak = val }
        .onChange(of: autoStartWork) { val in viewModel.settings.autoStartWork = val }
        .onChange(of: showFullScreenMessage) { val in viewModel.settings.showFullScreenMessage = val }
        .onChange(of: workEndMessage) { val in viewModel.settings.workEndMessage = val }
        .onChange(of: shortBreakEndMessage) { val in viewModel.settings.shortBreakEndMessage = val }
        .onChange(of: longBreakEndMessage) { val in viewModel.settings.longBreakEndMessage = val }
    }

    private let colorPresets: [(String, Double, Double, Double)] = [
        ("Mint",    0.3, 0.9, 0.6), ("Sky",     0.3, 0.7, 1.0), ("Coral",   1.0, 0.45, 0.4),
        ("Amber",   1.0, 0.78, 0.2), ("Violet",  0.7, 0.4, 1.0), ("Rose",    1.0, 0.4, 0.65)
    ]

    private func loadCurrentValues() {
        workMinutes = viewModel.session.workDuration / 60
        shortBreakMinutes = viewModel.session.shortBreakDuration / 60
        longBreakMinutes = viewModel.session.longBreakDuration / 60
        cycles = Double(viewModel.session.cyclesBeforeLongBreak)
        
        timerSize = viewModel.settings.timerSize
        transparency = round(viewModel.settings.transparency * 100)
        timerColorRed = viewModel.settings.timerColorRed
        timerColorGreen = viewModel.settings.timerColorGreen
        timerColorBlue = viewModel.settings.timerColorBlue
        
        clickThrough = viewModel.settings.clickThrough
        soundEnabled = viewModel.settings.soundEnabled
        autoStartBreak = viewModel.settings.autoStartBreak
        autoStartWork = viewModel.settings.autoStartWork
        
        showFullScreenMessage = viewModel.settings.showFullScreenMessage
        workEndMessage = viewModel.settings.workEndMessage
        shortBreakEndMessage = viewModel.settings.shortBreakEndMessage
        longBreakEndMessage = viewModel.settings.longBreakEndMessage
    }

    private func applyAndDismiss() {
        viewModel.session.workDuration = workMinutes * 60
        viewModel.session.shortBreakDuration = shortBreakMinutes * 60
        viewModel.session.longBreakDuration = longBreakMinutes * 60
        viewModel.session.cyclesBeforeLongBreak = Int(cycles)
        if viewModel.session.isPaused {
            viewModel.session.remainingTime = viewModel.session.totalDurationForCurrentPhase
            viewModel.progress = 1.0
        }
        viewModel.saveSettings()
        dismiss()
    }
}

private struct SliderRow: View {
    let label: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let unit: String

    var body: some View {
        HStack {
            Text(label).frame(width: 160, alignment: .leading)
            Slider(value: $value, in: range, step: 1)
            Text("\(Int(value))\(unit.isEmpty ? "" : " " + unit)")
                .monospacedDigit()
                .frame(width: 60, alignment: .trailing)
        }
    }
}

private struct PresetButton: View {
    let title: String
    let action: () -> Void
    var body: some View { Button(title, action: action).buttonStyle(.bordered) }
}

private struct ShortcutRow: View {
    let keys: String
    let action: String
    var body: some View {
        HStack {
            Text(keys)
                .font(.system(.caption, design: .monospaced))
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(Color.secondary.opacity(0.15))
                .cornerRadius(4)
            Text(action).foregroundStyle(.secondary)
        }
    }
}
