import Foundation

// MARK: - Slide

@Observable
class Slide: Identifiable {
    let id: UUID
    var url: String
    var notes: String
    var thumbnail: Data? // PNG data for sidebar thumbnails

    init(id: UUID = UUID(), url: String = "https://example.com", notes: String = "") {
        self.id = id
        self.url = url
        self.notes = notes
    }
}

// MARK: - PresentationState

@Observable
class PresentationState {
    var slides: [Slide] = [] {
        didSet { saveToDisk() }
    }
    var currentIndex: Int = 0
    var isPresenting: Bool = false
    var zoomLevel: Double = 1.0
    var showQROverlay: Bool = false
    var showSlideStrip: Bool = false
    var presentationStartTime: Date?

    private static let autosaveKey = "presentAutosavedURLs"
    private static let autosaveNotesKey = "presentAutosavedNotes"

    var elapsedSeconds: Int {
        guard let start = presentationStartTime else { return 0 }
        return Int(Date().timeIntervalSince(start))
    }

    var elapsedFormatted: String {
        let s = elapsedSeconds
        let m = s / 60
        let sec = s % 60
        return String(format: "%d:%02d", m, sec)
    }

    init() {
        if let urls = UserDefaults.standard.stringArray(forKey: Self.autosaveKey), !urls.isEmpty {
            let notes = UserDefaults.standard.stringArray(forKey: Self.autosaveNotesKey) ?? []
            self.slides = urls.enumerated().map { i, url in
                Slide(url: url, notes: i < notes.count ? notes[i] : "")
            }
        }
    }

    var currentSlide: Slide? {
        guard !slides.isEmpty, currentIndex >= 0, currentIndex < slides.count else { return nil }
        return slides[currentIndex]
    }

    func goToNext() {
        guard !slides.isEmpty else { return }
        currentIndex = (currentIndex + 1) % slides.count
    }

    func goToPrevious() {
        guard !slides.isEmpty else { return }
        currentIndex = (currentIndex - 1 + slides.count) % slides.count
    }

    func zoomIn() { zoomLevel = min(zoomLevel + 0.1, 5.0) }
    func zoomOut() { zoomLevel = max(zoomLevel - 0.1, 0.3) }
    func zoomReset() { zoomLevel = 1.0 }

    func saveToDisk() {
        let urls = slides.map { $0.url }
        let notes = slides.map { $0.notes }
        UserDefaults.standard.set(urls, forKey: Self.autosaveKey)
        UserDefaults.standard.set(notes, forKey: Self.autosaveNotesKey)
    }

    // File format: URL<tab>NOTES per line (tabs in notes replaced with spaces)
    // Backward-compatible: lines without tabs load with empty notes
    func loadFromFile(_ url: URL) -> Bool {
        guard let contents = try? String(contentsOf: url, encoding: .utf8) else { return false }
        let lines = contents.components(separatedBy: .newlines)
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard !lines.isEmpty else { return false }
        slides = lines.map { line in
            let parts = line.split(separator: "\t", maxSplits: 1).map(String.init)
            let slideURL = parts[0]
            let slideNotes = parts.count > 1 ? parts[1] : ""
            return Slide(url: slideURL, notes: slideNotes)
        }
        currentIndex = 0
        return true
    }

    func saveToFile(_ url: URL) -> Bool {
        let contents = slides.map { slide in
            if slide.notes.isEmpty {
                return slide.url
            }
            return "\(slide.url)\t\(slide.notes.replacingOccurrences(of: "\t", with: " "))"
        }.joined(separator: "\n") + "\n"
        do {
            try contents.write(to: url, atomically: true, encoding: .utf8)
            return true
        } catch {
            return false
        }
    }
}
