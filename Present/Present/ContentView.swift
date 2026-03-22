import SwiftUI
import AppKit

struct ContentView: View {
    @Bindable var state: PresentationState
    @State private var selection: UUID?
    @State private var showNotes: Bool = true

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 0) {
                List(selection: $selection) {
                    ForEach(Array(state.slides.enumerated()), id: \.element.id) { index, slide in
                        HStack(spacing: 8) {
                            // Thumbnail
                            if let thumbData = slide.thumbnail, let nsImage = NSImage(data: thumbData) {
                                Image(nsImage: nsImage)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 48, height: 32)
                                    .cornerRadius(4)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 4)
                                            .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                                    )
                            } else {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(Color.secondary.opacity(0.1))
                                    .frame(width: 48, height: 32)
                                    .overlay(
                                        Text("\(index + 1)")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    )
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                TextField("URL", text: Binding(
                                    get: { slide.url },
                                    set: { slide.url = $0; state.saveToDisk() }
                                ))
                                .textFieldStyle(.roundedBorder)
                                .font(.caption)

                                if !slide.notes.isEmpty {
                                    Text(slide.notes)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                        }
                        .tag(slide.id)
                        .draggable(slide.id.uuidString)
                        .dropDestination(for: String.self) { items, _ in
                            guard let draggedIDString = items.first,
                                let draggedID = UUID(uuidString: draggedIDString),
                                let fromIndex = state.slides.firstIndex(where: { $0.id == draggedID }),
                                let toIndex = state.slides.firstIndex(where: { $0.id == slide.id })
                            else { return false }
                            withAnimation {
                                state.slides.move(
                                    fromOffsets: IndexSet(integer: fromIndex),
                                    toOffset: toIndex > fromIndex ? toIndex + 1 : toIndex
                                )
                            }
                            return true
                        }
                    }
                }
                .listStyle(.sidebar)
                .onChange(of: selection) { _, newValue in
                    if let newValue,
                        let index = state.slides.firstIndex(where: { $0.id == newValue })
                    {
                        state.currentIndex = index
                    }
                }

                // Toolbar buttons
                HStack {
                    Button(action: addSlide) {
                        Image(systemName: "plus")
                    }
                    Button(action: deleteSelected) {
                        Image(systemName: "minus")
                    }
                    .disabled(selection == nil)
                    Spacer()
                    Button(action: { showNotes.toggle() }) {
                        Image(systemName: showNotes ? "note.text" : "note")
                    }
                    .help("Toggle notes panel")
                }
                .padding(8)
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 300, max: 500)
        } detail: {
            if let slide = state.currentSlide {
                VStack(spacing: 0) {
                    WebView(
                        url: slide.url,
                        pageZoom: state.zoomLevel,
                        onSnapshot: { image in
                            if let tiff = image.tiffRepresentation,
                                let bitmap = NSBitmapImageRep(data: tiff),
                                let png = bitmap.representation(using: .png, properties: [:])
                            {
                                slide.thumbnail = png
                            }
                        }
                    )

                    if showNotes {
                        Divider()
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Speaker Notes")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            TextEditor(text: Binding(
                                get: { slide.notes },
                                set: { slide.notes = $0; state.saveToDisk() }
                            ))
                            .font(.body)
                            .frame(height: 100)
                            .border(Color.secondary.opacity(0.2))
                        }
                        .padding(8)
                    }
                }
            } else {
                VStack {
                    Text("No slide selected")
                        .foregroundStyle(.secondary)
                    Text("Add a URL to get started")
                        .foregroundStyle(.tertiary)
                        .font(.caption)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private func addSlide() {
        let slide = Slide()
        state.slides.append(slide)
        selection = slide.id
        state.currentIndex = state.slides.count - 1
    }

    private func deleteSelected() {
        guard let selection else { return }
        if let index = state.slides.firstIndex(where: { $0.id == selection }) {
            state.slides.remove(at: index)
            if state.slides.isEmpty {
                self.selection = nil
                state.currentIndex = 0
            } else {
                let newIndex = min(index, state.slides.count - 1)
                state.currentIndex = newIndex
                self.selection = state.slides[newIndex].id
            }
        }
    }
}
