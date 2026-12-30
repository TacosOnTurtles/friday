import PhotosUI
import StarUI
import SwiftUI
import Vision

enum Pictures {
    /// Small enough to send, and without the place where it was taken.
    static func shrunk(_ data: Data, to side: Int = 1600) -> Data? {
        guard let from = CGImageSourceCreateWithData(data as CFData, nil),
            let image = CGImageSourceCreateThumbnailAtIndex(from, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: side] as CFDictionary) else { return nil }
        let out = NSMutableData()
        guard let to = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(to, image, nil)
        return CGImageDestinationFinalize(to) ? out as Data : nil
    }

    /// Read on this device.
    static func words(in png: Data) async -> String {
        await Task.detached {
            let find = VNRecognizeTextRequest()
            (find.recognitionLevel, find.usesLanguageCorrection) = (.accurate, true)
            try? VNImageRequestHandler(data: png).perform([find])
            return (find.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
        }.value
    }
}

extension Image {
    init?(data: Data) {
        guard let from = CGImageSourceCreateWithData(data as CFData, nil), let image = CGImageSourceCreateImageAtIndex(from, 0, nil) else { return nil }
        self.init(decorative: image, scale: 1)
    }
}

/// A photo from your library, or a new one.
struct PictureButton: View {
    @Environment(\.theme) private var theme
    @Binding var photo: Data?
    @State private var picked: PhotosPickerItem?
    @State private var picking = false
    @State private var taking = false

    var body: some View {
        Menu {
            #if os(iOS)
            if UIImagePickerController.isSourceTypeAvailable(.camera) { Button("Take a photo", systemImage: "camera") { taking = true } }
            #endif
            Button("Pick a photo", systemImage: "photo") { picking = true }
        } label: { Image(systemName: "plus").font(.system(size: 18, weight: .medium)).foregroundStyle(theme.quiet).frame(width: 44, height: 44).contentShape(.circle) }
            .menuStyle(.button).buttonStyle(.plain)
            .accessibilityLabel("Ask about a picture")
            .photosPicker(isPresented: $picking, selection: $picked, matching: .images)
            .onChange(of: picked) {
                guard let picked else { return }
                self.picked = nil
                Task { if let data = try? await picked.loadTransferable(type: Data.self) { photo = Pictures.shrunk(data) } }
            }
            #if os(iOS)
            .fullScreenCover(isPresented: $taking) { Camera { data in taking = false; if let data { photo = Pictures.shrunk(data) } }.ignoresSafeArea() }
            #endif
    }
}

#if os(iOS)
import AVFoundation

/// The iPhone's own camera screen.
private struct Camera: UIViewControllerRepresentable {
    let done: (Data?) -> Void
    func makeCoordinator() -> Taker { Taker(done) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let camera = UIImagePickerController()
        (camera.sourceType, camera.delegate) = (.camera, context.coordinator)
        return camera
    }
    func updateUIViewController(_ camera: UIImagePickerController, context: Context) {}

    final class Taker: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (Data?) -> Void
        init(_ done: @escaping (Data?) -> Void) { self.done = done }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) { done((info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.9)) }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { done(nil) }
    }
}

/// Looks for the code on your Mac's screen.
struct CodeScanner: UIViewControllerRepresentable {
    let found: (String) -> Void
    func makeUIViewController(context: Context) -> Scanner { Scanner(found) }
    func updateUIViewController(_ scanner: Scanner, context: Context) {}

    final class Scanner: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
        private let found: (String) -> Void
        nonisolated(unsafe) private let session = AVCaptureSession()
        private var picture: AVCaptureVideoPreviewLayer?
        private let queue = DispatchQueue(label: "friday.camera")
        init(_ found: @escaping (String) -> Void) { self.found = found; super.init(nibName: nil, bundle: nil) }
        required init?(coder: NSCoder) { nil }

        override func viewDidLoad() {
            super.viewDidLoad()
            Task {
                guard await AVCaptureDevice.requestAccess(for: .video), let camera = AVCaptureDevice.default(for: .video), let input = try? AVCaptureDeviceInput(device: camera), session.canAddInput(input) else { return }
                session.addInput(input)
                let codes = AVCaptureMetadataOutput()
                guard session.canAddOutput(codes) else { return }
                session.addOutput(codes)
                codes.setMetadataObjectsDelegate(self, queue: .main)
                codes.metadataObjectTypes = [.qr]
                let layer = AVCaptureVideoPreviewLayer(session: session)
                (layer.videoGravity, layer.frame) = (.resizeAspectFill, view.bounds)
                view.layer.addSublayer(layer)
                picture = layer
                queue.async { [session] in session.startRunning() }
            }
        }
        override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); picture?.frame = view.bounds }
        override func viewDidDisappear(_ animated: Bool) { super.viewDidDisappear(animated); queue.async { [session] in session.stopRunning() } }
        nonisolated func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject], from connection: AVCaptureConnection) {
            guard let text = (objects.first as? AVMetadataMachineReadableCodeObject)?.stringValue, text.hasPrefix("friday-pair") else { return }
            MainActor.assumeIsolated { found(text) }
        }
    }
}
#endif
