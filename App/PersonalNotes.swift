import SwiftUI
import Combine

struct PersonalNote: Identifiable, Codable {
    let id: UUID
    var title: String
    var body: String
    var updatedAt: Date
}

class NotesStore: ObservableObject {
    @Published var notes: [PersonalNote] = []
    /// Legacy UserDefaults key, migrated to `fileURL` on first load.
    private let legacyKey = "personalNotes"

    /// Notes are stored in Application Support with complete file protection, so they
    /// can't be read while the device is locked.
    private var fileURL: URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("personalNotes.json")
    }

    init() { load() }

    func load() {
        if let legacy = UserDefaults.standard.data(forKey: legacyKey),
           let decoded = try? JSONDecoder().decode([PersonalNote].self, from: legacy) {
            notes = decoded.sorted { $0.updatedAt > $1.updatedAt }
            // Only drop the old copy once the protected file has been written.
            if save() { UserDefaults.standard.removeObject(forKey: legacyKey) }
            return
        }
        guard let fileURL,
              let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([PersonalNote].self, from: data)
        else { return }
        notes = decoded.sorted { $0.updatedAt > $1.updatedAt }
    }

    func add(title: String, body: String) {
        let note = PersonalNote(id: UUID(), title: title, body: body, updatedAt: Date())
        notes.insert(note, at: 0)
        save()
    }

    func update(_ note: PersonalNote) {
        var updated = note
        updated.updatedAt = Date()
        if let index = notes.firstIndex(where: { $0.id == note.id }) {
            notes[index] = updated
        }
        notes.sort { $0.updatedAt > $1.updatedAt }
        save()
    }

    func delete(_ note: PersonalNote) {
        notes.removeAll { $0.id == note.id }
        save()
    }

    @discardableResult
    private func save() -> Bool {
        guard let fileURL, let data = try? JSONEncoder().encode(notes) else { return false }
        do {
            try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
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

    private var relativeDateFormatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f
    }()

    var body: some View {
        Group {
            if store.notes.isEmpty {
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
                        indexSet.forEach { store.delete(store.notes[$0]) }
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
            }
        }
        .sheet(isPresented: $showingNewNote) {
            NavigationStack {
                NoteEditorView(store: store, note: nil)
            }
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
    @FocusState private var titleFocused: Bool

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
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Save") {
                    let trimmedTitle = title.trimmingCharacters(in: .whitespaces)
                    if let existing = note {
                        var updated = existing
                        updated.title = trimmedTitle
                        updated.body = noteBody
                        store.update(updated)
                    } else {
                        store.add(title: trimmedTitle, body: noteBody)
                    }
                    dismiss()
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
