import SwiftUI

struct ContentView: View {
    @StateObject private var chatViewModel = ChatViewModel()
    @StateObject private var livePreviewViewModel = LivePreviewViewModel()

    var body: some View {
        TabView {
            ChatScreen(viewModel: chatViewModel)
                .tabItem {
                    Label("Chat", systemImage: "ellipsis.message.fill")
                }

            LivePreviewView(viewModel: livePreviewViewModel)
                .tabItem {
                    Label("Live View", systemImage: "camera.viewfinder")
                }
        }
    }
}

struct ChatScreen: View {
    @ObservedObject var viewModel: ChatViewModel

    var body: some View {
        NavigationStack {
            ZStack {
                AngularGradient(
                    gradient: Gradient(colors: [.black, .purple.opacity(0.6), .blue.opacity(0.5)]),
                    center: .topLeading
                )
                    .ignoresSafeArea()

                VStack(spacing: 20) {
                    Text("Chat")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.bottom, 4)
                    chatTimeline
                    composer
                }
                .padding(.horizontal)
                .padding(.bottom, 10)
                .padding(.top,-40)
            }
            .overlay(alignment: .topLeading) {
                statusBadge
                    .padding(.leading)
                    .padding(.top, 8)
            }
            .navigationBarTitleDisplayMode(.inline)
            .navigationTitle("Chat")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        viewModel.refreshAvailabilityStatus()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(viewModel.isResponding)
                }
            }
        }
        .onAppear {
            viewModel.refreshAvailabilityStatus()
        }
    }

    private var chatTimeline: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(viewModel.messages) { message in
                        MessageBubble(message: message)
                            .id(message.id)
                    }

                    if viewModel.isResponding {
                        MessageBubble(
                            message: Message(
                                id: UUID(),
                                text: "Sto pensando...",
                                isUser: false,
                                isStreaming: true
                            )
                        )
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 10)
            }
            .background(
                RoundedRectangle(cornerRadius: 28)
                    .fill(Color.white.opacity(0.08))
                    .overlay(
                        RoundedRectangle(cornerRadius: 28)
                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    )
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: viewModel.messages.count) { _, _ in
                if let lastID = viewModel.messages.last?.id {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        proxy.scrollTo(lastID, anchor: .bottom)
                    }
                }
            }
        }
    }

    private var statusBadge: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(viewModel.isModelReady ? Color.green : Color.orange)
                .frame(width: 10, height: 10)
            Text(viewModel.isModelReady ? "AI pronta" : "AI offline")
                .font(.caption.bold())
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color.black.opacity(0.4), in: Capsule())
    }

    private var composer: some View {
        HStack(spacing: 12) {
            TextField("Scrivi qui…", text: $viewModel.input, axis: .vertical)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 18)
                        .fill(Color(uiColor: .secondarySystemBackground))
                )
                .lineLimit(1...4)

            Button {
                viewModel.send()
            } label: {
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                      .padding(12)
                    .background(Circle().fill(viewModel.canSend ? Color.accentColor : Color.gray))
            }
            .disabled(!viewModel.canSend)
        }
    }
}

private struct MessageBubble: View {
    let message: Message

    var body: some View {
        HStack {
            if message.isUser { Spacer() }
            VStack(alignment: .leading, spacing: 4) {
                Text(message.isUser ? "Tu" : "Assistant")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(message.text.isEmpty ? "…" : message.text)
                    .font(message.isStreaming ? .body.monospaced() : .body)
                    .foregroundStyle(message.isUser ? .white : .black)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(bubbleStyle(for: message))
                    .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
            )
            .frame(maxWidth: 320, alignment: .leading)
            if !message.isUser { Spacer() }
        }
        .transition(.opacity.combined(with: .scale))
    }
}

private extension ChatViewModel {
    var canSend: Bool {
        !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && isModelReady && !isResponding
    }
}

private func bubbleStyle(for message: Message) -> AnyShapeStyle {
    if message.isUser {
        let gradient = LinearGradient(
            colors: [.blue, .purple],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        return AnyShapeStyle(gradient)
    } else {
        return AnyShapeStyle(Color.white.opacity(0.95))
    }
}

#Preview {
    ContentView()
}
