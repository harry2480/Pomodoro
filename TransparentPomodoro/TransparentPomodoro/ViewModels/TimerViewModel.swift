import Foundation
import SwiftUI
import UserNotifications
import AVFoundation
import Combine

@MainActor
class TimerViewModel: ObservableObject {
    @Published var session: PomodoroSession
    @Published var settings: AppSettings

    let phaseEndedPublisher = PassthroughSubject<String, Never>()

    // Derived published property for smooth arc
    @Published var progress: Double = 1.0

    private var timer: Timer?
    private var audioPlayer: AVAudioPlayer?

    private let sessionKey = "pomodoroSession"
    private let settingsKey = "appSettings"

    init() {
        if let data = UserDefaults.standard.data(forKey: "pomodoroSession"),
           let saved = try? JSONDecoder().decode(PomodoroSession.self, from: data) {
            session = saved
        } else {
            session = PomodoroSession()
        }

        if let data = UserDefaults.standard.data(forKey: "appSettings"),
           let saved = try? JSONDecoder().decode(AppSettings.self, from: data) {
            settings = saved
        } else {
            settings = AppSettings()
        }

        progress = session.remainingTime / session.totalDurationForCurrentPhase
        requestNotificationPermission()
        setupAudio()
    }

    // MARK: - Timer Control

    func startTimer() {
        guard session.isPaused else { return }
        session.isPaused = false
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick()
            }
        }
        RunLoop.main.add(timer!, forMode: .common)
    }

    func pauseTimer() {
        session.isPaused = true
        timer?.invalidate()
        timer = nil
        persist()
    }

    func toggleTimer() {
        if session.isPaused {
            startTimer()
        } else {
            pauseTimer()
        }
    }

    func resetTimer() {
        pauseTimer()
        session.remainingTime = session.totalDurationForCurrentPhase
        progress = 1.0
    }

    func skipPhase() {
        pauseTimer()
        session.advanceToNextPhase()
        progress = 1.0
        persist()
    }

    // MARK: - Private

    private func tick() {
        guard !session.isPaused, session.remainingTime > 0 else { return }
        session.remainingTime -= 1
        progress = session.remainingTime / session.totalDurationForCurrentPhase
        if session.remainingTime <= 0 {
            sessionCompleted()
        }
    }

    private func sessionCompleted() {
        pauseTimer()
        sendNotification()
        playSound()

        let autoStart: Bool
        if session.isWorking {
            autoStart = settings.autoStartBreak
        } else {
            autoStart = settings.autoStartWork
        }

        if settings.showFullScreenMessage {
            let message: String
            switch session.currentPhase {
            case .work: message = settings.workEndMessage
            case .shortBreak: message = settings.shortBreakEndMessage
            case .longBreak: message = settings.longBreakEndMessage
            }
            if !message.trimmingCharacters(in: .whitespaces).isEmpty {
                phaseEndedPublisher.send(message)
            }
        }

        session.advanceToNextPhase()
        progress = 1.0
        persist()

        if autoStart {
            startTimer()
        }
    }

    // MARK: - Notifications

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func sendNotification() {
        let content = UNMutableNotificationContent()
        if session.isWorking {
            content.title = "🍅 Work session done!"
            content.body = "Time for a break. You earned it."
        } else {
            content.title = "☕ Break over!"
            content.body = "Ready to focus again?"
        }
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString,
                                             content: content,
                                             trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    // MARK: - Audio

    private func setupAudio() {
        guard let url = Bundle.main.url(forResource: "bell", withExtension: "aiff")
                ?? Bundle.main.url(forResource: "bell", withExtension: "wav")
                ?? Bundle.main.url(forResource: "bell", withExtension: "mp3") else { return }
        audioPlayer = try? AVAudioPlayer(contentsOf: url)
        audioPlayer?.prepareToPlay()
    }

    private func playSound() {
        guard settings.soundEnabled else { return }
        if audioPlayer != nil {
            audioPlayer?.play()
        } else {
            // Fallback: system beep
            NSSound.beep()
        }
    }

    // MARK: - Persistence

    func persist() {
        if let data = try? JSONEncoder().encode(session) {
            UserDefaults.standard.set(data, forKey: sessionKey)
        }
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: settingsKey)
        }
    }

    func saveSettings() {
        persist()
    }

    // MARK: - Formatting

    func formattedTime() -> String {
        let total = Int(session.remainingTime)
        let m = total / 60
        let s = total % 60
        return String(format: "%02d:%02d", m, s)
    }

    var phaseLabel: String {
        switch session.currentPhase {
        case .work: return "FOCUS"
        case .shortBreak: return "BREAK"
        case .longBreak: return "LONG BREAK"
        }
    }

    var timerColor: Color {
        Color(red: settings.timerColorRed,
              green: settings.timerColorGreen,
              blue: settings.timerColorBlue)
    }
}
