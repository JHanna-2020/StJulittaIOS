import SwiftUI
import Combine

struct PersonalNote: Identifiable, Codable {
    let id: UUID
    var title: String
    var body: String
    var updatedAt: Date
}

class NotesStore: ObservableObject {
    @Published private(set) var notes: [PersonalNote] = []
    /// The saved notes exist but couldn't be read. Nothing is written while this is true,
    /// or the next save would replace them all.
    @Published private(set) var loadFailed = false
    /// Legacy UserDefaults key, migrated to `fileURL` on first load.
    private let legacyKey = "personalNotes"

    /// Notes are stored in Application Support with complete file protection, so they
    /// can't be read while the device is locked.
    private let fileURL: URL

    init(fileURL: URL = .applicationSupportDirectory.appendingPathComponent("personalNotes.json")) {
        self.fileURL = fileURL
        load()
    }

    func load() {
        loadFailed = false
        if let legacy = UserDefaults.standard.data(forKey: legacyKey),
           let decoded = try? JSONDecoder().decode([PersonalNote].self, from: legacy) {
            notes = decoded.sorted { $0.updatedAt > $1.updatedAt }
            // Only drop the old copy once the protected file has been written.
            if write(notes) { UserDefaults.standard.removeObject(forKey: legacyKey) }
            return
        }
        do {
            let decoded = try JSONDecoder().decode([PersonalNote].self, from: Data(contentsOf: fileURL))
            notes = decoded.sorted { $0.updatedAt > $1.updatedAt }
        } catch CocoaError.fileReadNoSuchFile {
            // No notes yet.
        } catch is DecodingError {
            // Damaged file: keep it under another name so new notes can still be saved.
            let copy = fileURL.appendingPathExtension("damaged-\(Int(Date().timeIntervalSince1970))")
            do { try FileManager.default.moveItem(at: fileURL, to: copy) } catch { loadFailed = true }
        } catch {
            loadFailed = true
        }
    }

    // Each of these changes the list only if it was saved, and returns whether it was.

    func add(title: String, body: String) -> Bool {
        save([PersonalNote(id: UUID(), title: title, body: body, updatedAt: Date())] + notes)
    }

    func update(_ note: PersonalNote) -> Bool {
        var updated = note
        updated.updatedAt = Date()
        return save([updated] + notes.filter { $0.id != note.id })
    }

    func delete(_ note: PersonalNote) -> Bool {
        save(notes.filter { $0.id != note.id })
    }

    private func save(_ newNotes: [PersonalNote]) -> Bool {
        guard !loadFailed, write(newNotes) else { return false }
        notes = newNotes
        return true
    }

    private func write(_ notes: [PersonalNote]) -> Bool {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(notes).write(to: fileURL, options: [.atomic, .completeFileProtection])
            return true
        } catch {
            return false
        }
    }
}

struct PersonalNotesView: View {
    @AppStorage("appFontSize") private var appFontSize: Double = 16
    @StateObject private var store = NotesStore()
    @State private var showingNewNote = false
    @State private var showDeleteFailed = false

    private var relativeDateFormatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f
    }()

    var body: some View {
        Group {
            if store.loadFailed {
                VStack(spacing: 12) {
                    Text("Your notes couldn't be opened. They are still on this device.")
                        .font(.system(size: appFontSize))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    Button("Try Again") { store.load() }
                        .buttonStyle(.bordered)
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if store.notes.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "note.text")
                        .font(.system(size: 48, weight: .thin))
                        .foregroundColor(.secondary)
                    Text("No notes yet")
                        .font(.system(size: appFontSize))
                        .foregroundColor(.secondary)
                    Text("Tap + to write your first note")
                        .font(.system(size: appFontSize - 2))
                        .foregroundColor(Color(.tertiaryLabel))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(store.notes) { note in
                        NavigationLink {
                            NoteEditorView(store: store, note: note)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(note.title)
                                    .font(.system(size: appFontSize, weight: .medium))
                                    .lineLimit(1)
                                if !note.body.isEmpty {
                                    Text(note.body)
                                        .font(.system(size: appFontSize - 2))
                                        .foregroundColor(.secondary)
                                        .lineLimit(2)
                                }
                                Text(relativeDateFormatter.localizedString(for: note.updatedAt, relativeTo: Date()))
                                    .font(.system(size: appFontSize - 4))
                                    .foregroundColor(Color(.tertiaryLabel))
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .onDelete { indexSet in
                        let deleted = indexSet.map { store.notes[$0] }.allSatisfy { store.delete($0) }
                        if !deleted { showDeleteFailed = true }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Notes")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showingNewNote = true
                } label: {
                    Image(systemName: "square.and.pencil")
                }
                .disabled(store.loadFailed)
            }
        }
        .sheet(isPresented: $showingNewNote) {
            NavigationStack {
                NoteEditorView(store: store, note: nil)
            }
        }
        .alert("Couldn't Delete", isPresented: $showDeleteFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("The note is still here. Please try again.")
        }
    }
}

struct NoteEditorView: View {
    @AppStorage("appFontSize") private var appFontSize: Double = 16
    @Environment(\.dismiss) private var dismiss
    let store: NotesStore
    let note: PersonalNote?

    @State private var title: String
    @State private var noteBody: String
    @State private var showDiscardConfirm = false
    @State private var showSaveFailed = false
    @FocusState private var titleFocused: Bool

    private var hasChanges: Bool { title != note?.title ?? "" || noteBody != note?.body ?? "" }

    init(store: NotesStore, note: PersonalNote?) {
        self.store = store
        self.note = note
        _title = State(initialValue: note?.title ?? "")
        _noteBody = State(initialValue: note?.body ?? "")
    }

    var body: some View {
        VStack(spacing: 0) {
            TextField("Title", text: $title)
                .font(.system(size: appFontSize + 4, weight: .semibold))
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 8)
                .focused($titleFocused)

            Divider().padding(.horizontal, 16)

            ZStack(alignment: .topLeading) {
                if noteBody.isEmpty {
                    Text("Write your note…")
                        .font(.system(size: appFontSize))
                        .foregroundColor(Color(UIColor.placeholderText))
                        .padding(.horizontal, 20)
                        .padding(.top, 12)
                }
                TextEditor(text: $noteBody)
                    .font(.system(size: appFontSize))
                    .padding(.horizontal, 12)
                    .padding(.top, 4)
            }
            .frame(maxHeight: .infinity)
        }
        .navigationTitle(note == nil ? "New Note" : "Edit Note")
        .navigationBarTitleDisplayMode(.inline)
        // Swiping down or going back would throw the text away, so leaving goes through Cancel.
        .interactiveDismissDisabled(hasChanges)
        .navigationBarBackButtonHidden(hasChanges)
        .confirmationDialog("Discard your changes?", isPresented: $showDiscardConfirm, titleVisibility: .visible) {
            Button("Discard", role: .destructive) { dismiss() }
            Button("Keep Editing", role: .cancel) {}
        }
        .alert("Couldn't Save", isPresented: $showSaveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your note was not saved. Your iPhone may be out of space. Free some up, or copy your text somewhere else, then try again.")
        }
        .toolbar {
            if note == nil || hasChanges {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if hasChanges { showDiscardConfirm = true } else { dismiss() }
                    }
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Save") {
                    let trimmedTitle = title.trimmingCharacters(in: .whitespaces)
                    let saved: Bool
                    if let existing = note {
                        var updated = existing
                        updated.title = trimmedTitle
                        updated.body = noteBody
                        saved = store.update(updated)
                    } else {
                        saved = store.add(title: trimmedTitle, body: noteBody)
                    }
                    if saved { dismiss() } else { showSaveFailed = true }
                }
                .font(.system(size: appFontSize, weight: .semibold))
                .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .onAppear {
            if note == nil { titleFocused = true }
        }
    }
}
