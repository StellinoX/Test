import Foundation
import AVFoundation
import Vision
import Combine

@MainActor
final class LivePreviewViewModel: NSObject, ObservableObject {
    @Published var statusText: String = "Preparazione della camera…"
    @Published var latestPrediction: String = "Inquadra qualcosa per iniziare."
    @Published var isRunning: Bool = false

    let session = AVCaptureSession()

    private let videoOutput = AVCaptureVideoDataOutput()
    private let captureQueue = DispatchQueue(label: "LivePreviewCaptureQueue")
    /// Central square the model should focus on (normalized coordinates).
    private let focusRegion = CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5)

#if targetEnvironment(simulator)
    private let isSimulator = true
#else
    private let isSimulator = false
#endif

    override init() {
        super.init()
        if isSimulator {
            statusText = "Live View non disponibile nel simulatore."
            latestPrediction = "Esegui l'app su un dispositivo reale per usare la camera."
            return
        }
        configureSession()
    }

    func start() {
        guard !isSimulator else { return }
        guard !session.isRunning else { return }
        session.startRunning()
        statusText = "Sto analizzando la scena…"
        isRunning = true
    }

    func stop() {
        guard !isSimulator else { return }
        guard session.isRunning else { return }
        session.stopRunning()
        statusText = "Anteprima in pausa."
        isRunning = false
    }

    private func configureSession() {
        guard !isSimulator else { return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            setupSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted {
                        self.setupSession()
                    } else {
                        self.statusText = "Accesso camera negato."
                    }
                }
            }
        default:
            statusText = "Consenti l'accesso alla camera dalle impostazioni."
        }
    }

    private func setupSession() {
        session.beginConfiguration()
        session.sessionPreset = .high

        guard
            let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
            let input = try? AVCaptureDeviceInput(device: device),
            session.canAddInput(input)
        else {
            statusText = "Camera non disponibile."
            session.commitConfiguration()
            return
        }
        session.addInput(input)

        if session.canAddOutput(videoOutput) {
            videoOutput.videoSettings = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
            ]
            videoOutput.alwaysDiscardsLateVideoFrames = true
            videoOutput.setSampleBufferDelegate(self, queue: captureQueue)
            session.addOutput(videoOutput)
        } else {
            statusText = "Impossibile configurare l'output video."
        }

        session.commitConfiguration()
    }
}

extension LivePreviewViewModel: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard !isSimulator else { return }
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        do {
            try handler.perform([classificationRequest()])
        } catch {
            Task { @MainActor in
                self.statusText = "Errore analisi: \(error.localizedDescription)"
            }
        }
    }

    private func classificationRequest() -> VNClassifyImageRequest {
        let request = VNClassifyImageRequest { [weak self] request, error in
            guard let self else { return }
            if let error {
                Task { @MainActor in
                    self.statusText = "Errore Vision: \(error.localizedDescription)"
                }
                return
            }

            guard
                let results = request.results as? [VNClassificationObservation],
                let best = results.first
            else {
                Task { @MainActor in
                    self.latestPrediction = "Nessun oggetto riconosciuto."
                }
                return
            }

            let confidence = Int(best.confidence * 100)
            Task { @MainActor in
                self.latestPrediction = "\(best.identifier.capitalized) • \(confidence)%"
            }
        }
        request.preferBackgroundProcessing = true
        request.regionOfInterest = focusRegion
        return request
    }
}
