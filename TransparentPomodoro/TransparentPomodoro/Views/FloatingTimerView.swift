import SwiftUI

struct FloatingTimerView: View {
    @ObservedObject var viewModel: TimerViewModel
    @State private var isHovered: Bool = false

    var body: some View {
        ZStack {
            // Background ring (track)
            Circle()
                .stroke(viewModel.timerColor.opacity(0.15), lineWidth: ringWidth)

            // Progress arc
            Circle()
                .trim(from: 0, to: CGFloat(viewModel.progress))
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [
                            viewModel.timerColor,
                            viewModel.timerColor.opacity(0.5)
                        ]),
                        center: .center,
                        startAngle: .degrees(-90),
                        endAngle: .degrees(270)
                    ),
                    style: StrokeStyle(lineWidth: ringWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: viewModel.progress)

            // Center content
            VStack(spacing: 2) {
                Text(viewModel.phaseLabel)
                    .font(.system(size: labelFontSize, weight: .semibold, design: .rounded))
                    .foregroundColor(viewModel.timerColor.opacity(0.75))
                    .tracking(2)

                Text(viewModel.formattedTime())
                    .font(.system(size: timeFontSize, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)

                // Cycle dots
                HStack(spacing: 4) {
                    ForEach(0..<viewModel.session.cyclesBeforeLongBreak, id: \.self) { i in
                        Circle()
                            .fill(i < viewModel.session.currentCycle % viewModel.session.cyclesBeforeLongBreak
                                  || (viewModel.session.currentCycle == viewModel.session.cyclesBeforeLongBreak && i == viewModel.session.cyclesBeforeLongBreak - 1)
                                  ? viewModel.timerColor : viewModel.timerColor.opacity(0.25))
                            .frame(width: 5, height: 5)
                    }
                }
            }

            // Invisible tap area (only when click-through is off)
            if !viewModel.settings.clickThrough {
                Color.clear
                    .contentShape(Circle())
            }
        }
        .frame(width: size, height: size)
        .padding(32)
        .opacity(isHovered ? 1.0 : viewModel.settings.transparency)
        .onHover { hovered in
            withAnimation(.easeInOut(duration: 0.2)) {
                isHovered = hovered
            }
        }
        .shadow(color: viewModel.timerColor.opacity(0.3), radius: 12, x: 0, y: 0)
    }

    private var size: CGFloat { CGFloat(viewModel.settings.timerSize) }
    private var ringWidth: CGFloat { size * 0.08 }
    private var timeFontSize: CGFloat { size * 0.22 }
    private var labelFontSize: CGFloat { size * 0.095 }
}
