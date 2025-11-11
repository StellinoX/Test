import SwiftUI
import AVFoundation

struct LivePreviewView: View {
    @ObservedObject var viewModel: LivePreviewViewModel

    var body: some View {
        NavigationStack {
            ZStack {
                VideoPreviewLayerView(session: viewModel.session)
                    .ignoresSafeArea()

                VStack {
                    topStatusCard
                        .padding()
                    Spacer()
                    predictionCard
                        .padding()
                }
            }
            .navigationTitle("Live Preview")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        if viewModel.isRunning {
                            viewModel.stop()
                        } else {
                            viewModel.start()
                        }
                    } label: {
                        Image(systemName: viewModel.isRunning ? "pause.circle.fill" : "play.circle.fill")
                    }
                }
            }
        }
        .onAppear { viewModel.start() }
        .onDisappear { viewModel.stop() }
    }

    private var topStatusCard: some View {
        HStack {
            Image(systemName: "bolt.circle.fill")
                .font(.system(size: 32))
                .foregroundStyle(.yellow)

            Text(viewModel.statusText)
                .font(.headline)
                .foregroundStyle(.white)
                .lineLimit(2)

            Spacer()
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
        .shadow(radius: 10)
    }

    private var predictionCard: some View {
        VStack(spacing: 8) {
            Text("Cosa vedo")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(viewModel.latestPrediction)
                .font(.title3.bold())
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 28))
        .shadow(radius: 10)
    }
}

private struct VideoPreviewLayerView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.videoPreviewLayer.session = session
        view.videoPreviewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}
}

private final class PreviewView: UIView {
    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }

    var videoPreviewLayer: AVCaptureVideoPreviewLayer {
        layer as! AVCaptureVideoPreviewLayer
    }
}
