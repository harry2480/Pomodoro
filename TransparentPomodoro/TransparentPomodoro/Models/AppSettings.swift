import Foundation
import CoreGraphics

struct AppSettings: Codable {
    var transparency: Double = 0.85
    var timerSize: Double = 80.0
    var timerColorRed: Double = 0.5
    var timerColorGreen: Double = 0.9
    var timerColorBlue: Double = 0.6
    var positionX: Double = -1
    var positionY: Double = -1
    var clickThrough: Bool = false
    var soundEnabled: Bool = true
    var autoStartBreak: Bool = false
    var autoStartWork: Bool = false
    
    // Full screen messages
    var showFullScreenMessage: Bool = true
    var workEndMessage: String = "Work session complete! Take a break."
    var shortBreakEndMessage: String = "Short break over. Back to work!"
    var longBreakEndMessage: String = "Long break over. Ready to go?"

    // Preset helpers
    static let preset2505 = AppSettings()
    static var preset5010: AppSettings {
        var s = AppSettings()
        s.timerColorRed = 0.4; s.timerColorGreen = 0.6; s.timerColorBlue = 1.0
        return s
    }
}
