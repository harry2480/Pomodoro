import SwiftUI

/// Displayed briefly when a session completes (fade in/out).
struct SessionCompleteOverlayView: View {
    let message: String
    @Binding var isVisible: Bool
    @State private var opacity: Double = 0

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: isVisible ? "checkmark.circle.fill" : "timer")
                .font(.system(size: 36))
                .foregroundColor(.white)
            Text(message)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(.white)
        }
        .padding(24)
        .background(.ultraThinMaterial)
        .cornerRadius(16)
        .opacity(opacity)
        .onAppear {
            withAnimation(.easeIn(duration: 0.4)) { opacity = 1 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                withAnimation(.easeOut(duration: 0.5)) { opacity = 0 }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    isVisible = false
                }
            }
        }
    }
}
