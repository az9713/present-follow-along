import SwiftUI
import AppKit

// MARK: - PresentationView

struct PresentationView: View {
    @Bindable var state: PresentationState

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let slide = state.currentSlide {
                WebView(url: slide.url, pageZoom: state.zoomLevel)
            }

            // Slide strip overlay
            if state.showSlideStrip {
                VStack {
                    Spacer()
                    slideStripOverlay
                }
                .transition(.move(edge: .bottom))
            }

            // QR code overlay for audience view
            if state.showQROverlay {
                qrOverlay
            }

            // Slide counter
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Text("\(state.currentIndex + 1) / \(state.slides.count)")
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.black.opacity(0.6))
                        .foregroundStyle(.white.opacity(0.7))
                        .cornerRadius(4)
                        .padding(8)
                        .opacity(state.showSlideStrip ? 0 : 1)
                }
            }
        }
        .onKeyPress(.rightArrow) { _ in
            state.goToNext()
            return .handled
        }
        .onKeyPress(.leftArrow) { _ in
            state.goToPrevious()
            return .handled
        }
        .onKeyPress(.space) { _ in
            state.goToNext()
            return .handled
        }
        .onKeyPress("q") { _ in
            state.isPresenting = false
            return .handled
        }
        .onKeyPress("g") { _ in
            withAnimation(.easeInOut(duration: 0.2)) {
                state.showSlideStrip.toggle()
            }
            return .handled
        }
        .onKeyPress("l") { _ in
            withAnimation(.easeInOut(duration: 0.2)) {
                state.showQROverlay.toggle()
            }
            return .handled
        }
    }

    // MARK: - Slide Strip

    private var slideStripOverlay: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(state.slides.enumerated()), id: \.element.id) { index, slide in
                        Button {
                            state.currentIndex = index
                        } label: {
                            VStack(spacing: 4) {
                                if let thumbData = slide.thumbnail,
                                    let nsImage = NSImage(data: thumbData)
                                {
                                    Image(nsImage: nsImage)
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 120, height: 75)
                                } else {
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(Color.gray.opacity(0.3))
                                        .frame(width: 120, height: 75)
                                        .overlay(
                                            Text("\(index + 1)")
                                                .foregroundStyle(.white)
                                        )
                                }
                                Text("\(index + 1)")
                                    .font(.caption2)
                                    .foregroundStyle(.white)
                            }
                            .padding(4)
                            .background(
                                index == state.currentIndex
                                    ? Color.blue.opacity(0.5)
                                    : Color.clear
                            )
                            .cornerRadius(6)
                        }
                        .buttonStyle(.plain)
                        .id(index)
                    }
                }
                .padding(.horizontal, 16)
            }
            .frame(height: 110)
            .background(.black.opacity(0.85))
            .onChange(of: state.currentIndex) { _, newIndex in
                withAnimation {
                    proxy.scrollTo(newIndex, anchor: .center)
                }
            }
        }
    }

    // MARK: - QR Overlay

    private var qrOverlay: some View {
        VStack(spacing: 16) {
            Text("Scan to follow along")
                .font(.title2)
                .foregroundStyle(.white)

            // Generate QR code for the live endpoint
            if let qrImage = generateQRCode(from: "http://\(getLocalIP()):9123/live") {
                Image(nsImage: qrImage)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 250, height: 250)
            }

            Text("http://\(getLocalIP()):9123/live")
                .font(.body.monospaced())
                .foregroundStyle(.white.opacity(0.8))
        }
        .padding(40)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(.black.opacity(0.9))
        )
    }

    private func generateQRCode(from string: String) -> NSImage? {
        guard let data = string.data(using: .ascii),
            let filter = CIFilter(name: "CIQRCodeGenerator")
        else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let ciImage = filter.outputImage else { return nil }
        let transform = CGAffineTransform(scaleX: 10, y: 10)
        let scaled = ciImage.transformed(by: transform)
        let rep = NSCIImageRep(ciImage: scaled)
        let image = NSImage(size: rep.size)
        image.addRepresentation(rep)
        return image
    }

    private func getLocalIP() -> String {
        var address = "localhost"
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return address }
        defer { freeifaddrs(ifaddr) }
        for ptr in sequence(first: firstAddr, next: { $0.pointee.ifa_next }) {
            let interface = ptr.pointee
            let addrFamily = interface.ifa_addr.pointee.sa_family
            if addrFamily == UInt8(AF_INET) {
                let name = String(cString: interface.ifa_name)
                if name == "en0" || name == "en1" {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    getnameinfo(
                        interface.ifa_addr, socklen_t(interface.ifa_addr.pointee.sa_len),
                        &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST)
                    address = String(cString: hostname)
                    break
                }
            }
        }
        return address
    }
}

// MARK: - PresentationWindowController

class PresentationWindowController {
    private var window: NSWindow?

    func open(state: PresentationState) {
        guard window == nil else { return }
        let hostingController = NSHostingController(rootView: PresentationView(state: state))
        let window = NSWindow(contentViewController: hostingController)
        window.styleMask = []
        window.level = .screenSaver
        window.canHide = false
        if let screen = NSScreen.main {
            window.setFrame(screen.frame, display: true)
        }
        window.makeKeyAndOrderFront(nil)
        self.window = window
        state.isPresenting = true
        state.presentationStartTime = Date()
    }

    func close(state: PresentationState) {
        window?.close()
        window = nil
        state.isPresenting = false
        state.showSlideStrip = false
        state.showQROverlay = false
        state.presentationStartTime = nil
    }
}
