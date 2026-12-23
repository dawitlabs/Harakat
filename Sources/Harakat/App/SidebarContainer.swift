import SwiftUI

struct SidebarContainer<Content: View, Sidebar: View>: View {
    @Binding var isOpen: Bool
    let allowsEdgeSwipe: Bool
    @ViewBuilder let content: Content
    @ViewBuilder let sidebar: Sidebar

    @GestureState private var drag: CGFloat = 0
    @State private var available: CGFloat = 390
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let width = min(available * 0.86, 360)
        let shown = min(width, max(0, (isOpen ? width : 0) + drag))
        ZStack(alignment: .leading) {
            content.accessibilityHidden(isOpen)
            if allowsEdgeSwipe, !isOpen {
                Color.clear
                    .frame(width: 18)
                    .contentShape(.rect)
                    .gesture(dragGesture(width: width))
                    .accessibilityHidden(true)
            }
            if shown > 0 {
                Color.black.opacity(0.32 * shown / width)
                    .ignoresSafeArea()
                    .contentShape(.rect)
                    .onTapGesture { isOpen = false }
                    .gesture(dragGesture(width: width))
                    .accessibilityLabel("Close history")
                    .accessibilityAddTraits(.isButton)
                sidebar
                    .frame(width: width)
                    .background(Color(uiColor: .systemBackground), ignoresSafeAreaEdges: .all)
                    .offset(x: shown - width)
                    .simultaneousGesture(dragGesture(width: width), including: isOpen ? .all : .subviews)
                    .accessibilityAddTraits(.isModal)
                    .accessibilityAction(.escape) { isOpen = false }
                    .transition(.move(edge: .leading))
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { available = $0 }
        .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0), value: isOpen)
        .animation(reduceMotion ? nil : .interactiveSpring, value: drag)
    }

    private func dragGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .updating($drag) { value, drag, _ in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                drag = value.translation.width
            }
            .onEnded { value in
                let projected = (isOpen ? width : 0) + value.predictedEndTranslation.width
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                isOpen = projected > width / 2
            }
    }
}
