import SwiftUI
import AppKit

/// Wraps FloatingTimerView with drag-to-move and edge-snap behavior manipulating the NSWindow directly.
struct DraggableTimerView: View {
    @ObservedObject var viewModel: TimerViewModel

    @State private var isDragging: Bool = false
    @State private var scrollMonitor: Any?
    @State private var dragStartMouseLocation: NSPoint?
    @State private var dragStartWindowOrigin: NSPoint?

    private let windowPadding: CGFloat = 64 // space for padding: 32 per side

    var body: some View {
        FloatingTimerView(viewModel: viewModel)
            .background(Color.clear)
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { _ in
                        guard let window = NSApp.windows.first(where: { $0.level == .floating }) else { return }
                        if dragStartMouseLocation == nil {
                            dragStartMouseLocation = NSEvent.mouseLocation
                            dragStartWindowOrigin = window.frame.origin
                            isDragging = true
                        }
                        if let startMouse = dragStartMouseLocation, let startOrigin = dragStartWindowOrigin {
                            let currentMouse = NSEvent.mouseLocation
                            let deltaX = currentMouse.x - startMouse.x
                            let deltaY = currentMouse.y - startMouse.y
                            window.setFrameOrigin(NSPoint(x: startOrigin.x + deltaX, y: startOrigin.y + deltaY))
                        }
                    }
                    .onEnded { _ in
                        isDragging = false
                        guard let window = NSApp.windows.first(where: { $0.level == .floating }),
                              let screen = window.screen else { return }
                        dragStartMouseLocation = nil
                        dragStartWindowOrigin = nil
                        
                        let totalSize = CGFloat(viewModel.settings.timerSize) + windowPadding
                        let snap: CGFloat = 40
                        var x = window.frame.minX
                        var y = window.frame.minY
                        let maxX = screen.frame.maxX - totalSize
                        let maxY = screen.frame.maxY - totalSize
                        
                        if x < screen.frame.minX + snap { x = screen.frame.minX + 12 }
                        else if x > maxX - snap { x = maxX - 12 }
                        
                        if y < screen.frame.minY + snap { y = screen.frame.minY + 12 }
                        else if y > maxY - snap { y = maxY - 12 }
                        
                        window.setFrameOrigin(NSPoint(x: x, y: y))
                        
                        viewModel.settings.positionX = x / screen.frame.width
                        viewModel.settings.positionY = y / screen.frame.height
                        viewModel.saveSettings()
                    }
            )
            .onTapGesture {
                if !viewModel.settings.clickThrough {
                    viewModel.toggleTimer()
                }
            }
            .onHover { _ in } // keep hover active
            .onAppear {
                positionWindow()
                setupScrollListener()
            }
            .onDisappear {
                if let monitor = scrollMonitor {
                    NSEvent.removeMonitor(monitor)
                    scrollMonitor = nil
                }
            }
            .onChange(of: viewModel.settings.timerSize) { newSize in
                resizeWindow(newSize: CGFloat(newSize))
            }
    }

    private func setupScrollListener() {
        guard scrollMonitor == nil else { return }
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            // Only adjust transparency if mouse is over the timer and click-through is OFF
            guard !viewModel.settings.clickThrough, isDragging == false else { return event }

            if let window = NSApp.windows.first(where: { $0.level == .floating }) {
                // If the mouse is within the window bounds
                let mouseLocation = NSEvent.mouseLocation
                if window.frame.contains(mouseLocation) {
                    let delta = event.scrollingDeltaY
                    var newTrans = viewModel.settings.transparency + (delta > 0 ? 0.02 : -0.02)
                    newTrans = max(0.1, min(1.0, newTrans))
                    viewModel.settings.transparency = newTrans
                    return nil // Consume event
                }
            }
            return event
        }
    }

    // MARK: - Position helpers

    private func positionWindow() {
        guard let window = NSApp.windows.first(where: { $0.level == .floating }),
              let screen = NSScreen.main else { return }
              
        let ptX = viewModel.settings.positionX
        let ptY = viewModel.settings.positionY
        let totalSize = CGFloat(viewModel.settings.timerSize) + windowPadding

        window.setContentSize(NSSize(width: totalSize, height: totalSize))
        
        if ptX < 0 || ptY < 0 {
            window.setFrameOrigin(NSPoint(x: screen.frame.maxX - totalSize - 20, y: screen.frame.maxY - totalSize - 20))
        } else {
            window.setFrameOrigin(NSPoint(x: ptX * screen.frame.width, y: ptY * screen.frame.height))
        }
    }

    private func resizeWindow(newSize: CGFloat) {
        guard let window = NSApp.windows.first(where: { $0.level == .floating }),
              let screen = window.screen else { return }
        
        // Keep the center in the same place when resizing
        let oldCenter = NSPoint(x: window.frame.midX, y: window.frame.midY)
        let totalSize = newSize + windowPadding
        window.setContentSize(NSSize(width: totalSize, height: totalSize))
        
        var newX = oldCenter.x - totalSize / 2
        var newY = oldCenter.y - totalSize / 2
        
        if newX < screen.frame.minX { newX = screen.frame.minX }
        if newY < screen.frame.minY { newY = screen.frame.minY }
        if newX + totalSize > screen.frame.maxX { newX = screen.frame.maxX - totalSize }
        if newY + totalSize > screen.frame.maxY { newY = screen.frame.maxY - totalSize }
        
        window.setFrameOrigin(NSPoint(x: newX, y: newY))
        
        viewModel.settings.positionX = newX / screen.frame.width
        viewModel.settings.positionY = newY / screen.frame.height
    }
}
