import AppKit
import AVFoundation
import SwiftUI

private final class IslandCameraCapture: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "DesktopModules.IslandCamera")
    private let output = AVCapturePhotoOutput()
    private var configured = false
    private var photo: Data?
    private var completion: (@Sendable (Data?) -> Void)?

    func start(_ finished: @escaping @Sendable (Bool) -> Void) {
        queue.async {
            if !self.configured { self.configured = self.configure() }
            if self.configured && !self.session.isRunning { self.session.startRunning() }
            finished(self.session.isRunning)
        }
    }

    private func configure() -> Bool {
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else { return false }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        if session.canSetSessionPreset(.photo) { session.sessionPreset = .photo }
        guard session.canAddInput(input) else { return false }
        session.addInput(input)
        guard session.canAddOutput(output) else {
            session.removeInput(input)
            return false
        }
        session.addOutput(output)
        return true
    }

    func stop() {
        queue.async {
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    func takePhoto(_ finished: @escaping @Sendable (Data?) -> Void) {
        queue.async {
            guard self.session.isRunning, self.completion == nil,
                  let connection = self.output.connection(with: .video), connection.isActive,
                  self.output.availablePhotoCodecTypes.contains(.jpeg) else {
                finished(nil)
                return
            }
            self.photo = nil
            self.completion = finished
            self.output.capturePhoto(with: AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg]),
                                     delegate: self)
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let data = error == nil ? photo.fileDataRepresentation() : nil
        queue.async { self.photo = data }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings,
                     error: Error?) {
        let success = error == nil
        queue.async {
            let completion = self.completion
            self.completion = nil
            completion?(success ? self.photo : nil)
            self.photo = nil
        }
    }
}

@MainActor
final class IslandSelfieCamera: ObservableObject {
    enum Status { case off, starting, live }
    @Published private(set) var status = Status.off
    @Published private(set) var takingPhoto = false
    @Published private(set) var message: String?
    @Published private(set) var thumbnail: NSImage?
    @Published private(set) var countdown: Int?
    private let capture = IslandCameraCapture()
    private var request: UUID?

    var session: AVCaptureSession { capture.session }

    deinit { capture.stop() }

    func turnOn() {
        guard status == .off else { return }
        let ticket = UUID()
        request = ticket
        message = nil
        status = .starting
        Task { [weak self] in
            let allowed: Bool
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized: allowed = true
            case .notDetermined: allowed = await AVCaptureDevice.requestAccess(for: .video)
            default: allowed = false
            }
            guard let self, request == ticket else { return }
            guard allowed else {
                turnOff(message: "Allow camera access in System Settings.")
                return
            }
            capture.start { [weak self] running in
                Task { @MainActor in
                    guard let self, self.request == ticket else { return }
                    if running { self.status = .live }
                    else { self.turnOff(message: "Camera unavailable.") }
                }
            }
        }
    }

    func turnOff(message: String? = nil) {
        request = nil
        countdown = nil
        thumbnail = nil
        takingPhoto = false
        status = .off
        self.message = message
        capture.stop()
    }

    func takePhoto() {
        guard let ticket = request, status == .live, !takingPhoto else { return }
        takingPhoto = true
        message = nil
        if UserDefaults.standard.bool(forKey: "SelfieDelay") {
            Task { [weak self] in
                for number in [3,2,1] {
                    guard self?.request == ticket else { return }
                    self?.countdown = number
                    try? await Task.sleep(for: .seconds(1))
                }
                guard self?.request == ticket else { return }
                self?.countdown = nil
                self?.shoot(ticket)
            }
        } else { shoot(ticket) }
    }

    private func shoot(_ ticket: UUID) {
        message = "Saving…"
        capture.takePhoto { [weak self] data in
            Task { @MainActor in
                guard let self, self.request == ticket else { return }
                if let data {
                    await self.save(data, ticket: ticket)
                } else {
                    self.takingPhoto = false
                    self.message = "Couldn’t capture a photo."
                }
            }
        }
    }

    private func save(_ data: Data, ticket: UUID) async {
        let feedback = await Task.detached(priority: .userInitiated) {
            do {
                let downloads = try FileManager.default.url(for: .downloadsDirectory, in: .userDomainMask,
                                                            appropriateFor: nil, create: true)
                try IslandSelfieFile.save(data, in: downloads)
                return "Saved to Downloads"
            } catch {
                return "Couldn’t save to Downloads."
            }
        }.value
        if request == ticket {
            takingPhoto = false
            message = feedback
            if feedback == "Saved to Downloads" { thumbnail = NSImage(data: data) }
        }
    }
}

enum IslandSelfieFile {
    @discardableResult
    static func save(_ data: Data, in folder: URL, at date: Date = Date()) throws -> URL {
        let manager = FileManager.default
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HH-mm-ss"
        let stem = "selfie-" + formatter.string(from: date)
        let staged = folder.appendingPathComponent(".selfie-\(UUID())")
        defer { try? manager.removeItem(at: staged) }
        try data.write(to: staged, options: .withoutOverwriting)
        var number = 1
        while true {
            let suffix = number == 1 ? "" : "-\(number)"
            let target = folder.appendingPathComponent(stem + suffix).appendingPathExtension("jpg")
            do {
                try manager.moveItem(at: staged, to: target)
                return target
            } catch let error as CocoaError where error.code == .fileWriteFileExists {
                number += 1
            }
        }
    }
}

private struct IslandCameraPreview: NSViewRepresentable {
    let session: AVCaptureSession
    let mirrored: Bool

    func makeNSView(context: Context) -> Preview {
        let view = Preview()
        view.wantsLayer = true
        view.layer = AVCaptureVideoPreviewLayer(session: session)
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ view: Preview, context: Context) {
        guard let preview = view.layer as? AVCaptureVideoPreviewLayer else { return }
        preview.videoGravity = .resizeAspectFill
        if let connection = preview.connection, connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = mirrored
        }
    }

    static func dismantleNSView(_ view: Preview, coordinator: ()) {
        (view.layer as? AVCaptureVideoPreviewLayer)?.session = nil
    }

    class Preview: NSView {
        override var wantsUpdateLayer: Bool { true }
    }
}

struct IslandSelfieCameraCard: View {
    let presented: Bool
    let keepOpen: () -> Void
    @ObservedObject var camera: IslandSelfieCamera
    var horizontalInset: CGFloat = 10
    @State private var mirrored = true

    var body: some View {
        Group {
            if camera.status == .live {
                IslandCameraPreview(session: camera.session, mirrored: mirrored)
                    .overlay {
                        if let seconds = camera.countdown {
                            Text(String(seconds)).font(.title.bold()).padding(8).background(.black.opacity(0.55), in: Circle())
                        }
                    }
                    .accessibilityHidden(true)
                    .overlay(alignment: .topLeading) {
                        Label {
                            Text("Live").foregroundStyle(.white)
                        } icon: {
                            Circle().fill(.green).frame(width: 5, height: 5)
                        }
                        .font(.system(size: 10, weight: .semibold))
                        .padding(.horizontal, 6).padding(.vertical, 4)
                        .background(.black.opacity(0.72), in: Capsule())
                        .padding(6)
                    }
                    .overlay(alignment: .topTrailing) {
                        if let message = camera.message {
                            Text(message)
                                .font(.system(size: 10, weight: .semibold))
                                .padding(.horizontal, 6).padding(.vertical, 4)
                                .background(.black.opacity(0.72), in: Capsule())
                                .padding(6)
                        }
                    }
                    .overlay(alignment: .bottom) {
                        HStack {
                            Button { mirrored.toggle() } label: {
                                Image(systemName: "arrow.left.arrow.right").frame(width: 30, height: 30)
                            }
                            .accessibilityLabel(mirrored ? "Unmirror preview" : "Mirror preview")
                            Spacer()
                            Button {
                                keepOpen()
                                camera.takePhoto()
                            } label: {
                                Circle().fill(.white).padding(3)
                                    .overlay { Circle().strokeBorder(.white, lineWidth: 1.5) }
                                    .frame(width: 29, height: 29)
                            }
                            .accessibilityLabel("Take photo")
                            .disabled(camera.takingPhoto)
                            Spacer()
                            if let photo = camera.thumbnail {
                                Image(nsImage: photo).resizable().scaledToFill().frame(width: 26, height: 26)
                                    .clipShape(RoundedRectangle(cornerRadius: 5)).accessibilityLabel("Last photo")
                            }
                            Button { camera.turnOff() } label: {
                                Image(systemName: "video.slash").frame(width: 30, height: 30)
                            }
                            .accessibilityLabel("Turn off camera")
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .buttonStyle(.plain)
                        .padding(3)
                        .background(.black.opacity(0.72), in: Capsule())
                        .padding(6)
                    }
            } else {
                VStack(spacing: 6) {
                    if camera.status == .starting {
                        ProgressView().controlSize(.small)
                        Text("Starting camera…").font(.system(size: 11))
                        Button("Cancel") { camera.turnOff() }.controlSize(.small)
                    } else {
                        Image(systemName: "video.slash").font(.system(size: 21)).foregroundStyle(.secondary)
                        Text("Camera off").font(.system(size: 12, weight: .semibold))
                        Button("Turn On Camera") {
                            guard presented else { return }
                            keepOpen()
                            camera.turnOn()
                        }
                        .controlSize(.small)
                        if let message = camera.message {
                            Text(message).font(.system(size: 10)).foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                }
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.white.opacity(0.04))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .padding(.horizontal, horizontalInset)
        .padding(.bottom, 10)
        .onDisappear { camera.turnOff() }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureSession.wasInterruptedNotification, object: camera.session)
            .receive(on: RunLoop.main)) { _ in
            if camera.status == .live { camera.turnOff(message: "Camera interrupted.") }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureSession.didStopRunningNotification, object: camera.session)
            .receive(on: RunLoop.main)) { _ in
            if camera.status == .live, !camera.session.isRunning { camera.turnOff(message: "Camera disconnected.") }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureSession.runtimeErrorNotification, object: camera.session)
            .receive(on: RunLoop.main)) { _ in
            if camera.status == .live { camera.turnOff(message: "Camera unavailable.") }
        }
    }
}
