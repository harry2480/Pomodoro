import Foundation

struct PomodoroSession: Codable {
    var workDuration: TimeInterval = 25 * 60
    var shortBreakDuration: TimeInterval = 5 * 60
    var longBreakDuration: TimeInterval = 15 * 60
    var cyclesBeforeLongBreak: Int = 4

    var currentCycle: Int = 0
    var remainingTime: TimeInterval = 25 * 60
    var isWorking: Bool = true
    var isPaused: Bool = true

    enum SessionPhase {
        case work, shortBreak, longBreak
    }

    var currentPhase: SessionPhase {
        if isWorking { return .work }
        if currentCycle % cyclesBeforeLongBreak == 0 && currentCycle > 0 {
            return .longBreak
        }
        return .shortBreak
    }

    var totalDurationForCurrentPhase: TimeInterval {
        switch currentPhase {
        case .work: return workDuration
        case .shortBreak: return shortBreakDuration
        case .longBreak: return longBreakDuration
        }
    }

    mutating func advanceToNextPhase() {
        if isWorking {
            currentCycle += 1
            isWorking = false
            remainingTime = (currentCycle % cyclesBeforeLongBreak == 0)
                ? longBreakDuration
                : shortBreakDuration
        } else {
            isWorking = true
            remainingTime = workDuration
        }
        isPaused = true
    }
}
