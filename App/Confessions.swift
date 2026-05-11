import SwiftUI
import FirebaseFirestore
import Combine
// MARK: - Model

struct ConfessionSlot: Identifiable {
    let id: String
    let dateTime: Date
    var isBooked: Bool
    var bookedName: String
    var bookedPhone: String
}

// MARK: - Store

class ConfessionStore: ObservableObject {
    @Published var slots: [ConfessionSlot] = []
    private var listener: ListenerRegistration?

    func startListening() {
        let now = Timestamp(date: Date())
        listener = Firestore.firestore()
            .collection("confession_slots")
            .whereField("dateTime", isGreaterThanOrEqualTo: now)
            .order(by: "dateTime")
            .addSnapshotListener { [weak self] snapshot, _ in
                guard let snapshot else { return }
                self?.slots = snapshot.documents.compactMap { doc in
                    guard let ts = doc["dateTime"] as? Timestamp else { return nil }
                    return ConfessionSlot(
                        id: doc.documentID,
                        dateTime: ts.dateValue(),
                        isBooked: doc["isBooked"] as? Bool ?? false,
                        bookedName: doc["bookedName"] as? String ?? "",
                        bookedPhone: doc["bookedPhone"] as? String ?? ""
                    )
                }
            }
    }

    func stopListening() {
        listener?.remove()
    }

    func book(slot: ConfessionSlot, name: String, phone: String, completion: @escaping (Error?) -> Void) {
        Firestore.firestore().collection("confession_slots").document(slot.id).updateData([
            "isBooked": true,
            "bookedName": name,
            "bookedPhone": phone
        ], completion: completion)
    }

    func cancel(slot: ConfessionSlot, completion: @escaping (Error?) -> Void) {
        Firestore.firestore().collection("confession_slots").document(slot.id).updateData([
            "isBooked": false,
            "bookedName": "",
            "bookedPhone": ""
        ], completion: completion)
    }
}

// MARK: - User-Facing View

struct ConfessionsView: View {
    @AppStorage("appFontSize") private var fontSize: Double = 16
    @AppStorage("myBookedSlotID") private var myBookedSlotID: String = ""
    @StateObject private var store = ConfessionStore()
    @State private var selectedSlot: ConfessionSlot?

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMM d"
        return f
    }()

    private var slotsByDate: [(String, [ConfessionSlot])] {
        let grouped = Dictionary(grouping: store.slots) { slot in
            Self.dayFormatter.string(from: slot.dateTime)
        }
        return grouped
            .map { (key, value) in (key, value.sorted { $0.dateTime < $1.dateTime }) }
            .sorted { a, b in
                (a.1.first?.dateTime ?? .distantFuture) < (b.1.first?.dateTime ?? .distantFuture)
            }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if store.slots.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "clock.badge.xmark")
                            .font(.system(size: 52))
                            .foregroundColor(.secondary)
                        Text("No confession times available")
                            .font(.system(size: fontSize, weight: .medium))
                            .foregroundColor(.secondary)
                        Text("Check back later or contact the church.")
                            .font(.system(size: fontSize - 2))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 60)
                } else {
                    ForEach(slotsByDate, id: \.0) { dateLabel, slots in
                        VStack(alignment: .leading, spacing: 10) {
                            Text(dateLabel)
                                .font(.system(size: fontSize - 1, weight: .semibold))
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 4)

                            ForEach(slots) { slot in
                                SlotRow(
                                    slot: slot,
                                    fontSize: fontSize,
                                    isMyBooking: slot.id == myBookedSlotID
                                ) {
                                    selectedSlot = slot
                                } onCancel: {
                                    cancelBooking(slot: slot)
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Confession Times")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedSlot) { slot in
            BookingSheet(slot: slot, store: store, fontSize: fontSize) { bookedSlotID in
                myBookedSlotID = bookedSlotID
            }
        }
        .onAppear { store.startListening() }
        .onDisappear { store.stopListening() }
    }

    private func cancelBooking(slot: ConfessionSlot) {
        let name = slot.bookedName
        let phone = slot.bookedPhone
        let dateTime = slot.dateTime
        store.cancel(slot: slot) { error in
            guard error == nil else { return }
            myBookedSlotID = ""
            notifyPriestOfCancellation(name: name, phone: phone, dateTime: dateTime)
        }
    }

    private static let cancellationFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .full
        f.timeStyle = .short
        return f
    }()

    private func notifyPriestOfCancellation(name: String, phone: String, dateTime: Date) {
        guard let url = URL(string: "https://api.media-d35.workers.dev") else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: [
            "service": "confessionCancellation",
            "name": name,
            "phone": phone,
            "dateTime": Self.cancellationFormatter.string(from: dateTime)
        ])
        URLSession.shared.dataTask(with: req) { _, _, _ in }.resume()
    }
}

// MARK: - Slot Row

private struct SlotRow: View {
    let slot: ConfessionSlot
    let fontSize: Double
    let isMyBooking: Bool
    let onTap: () -> Void
    let onCancel: () -> Void

    @State private var showCancelConfirm = false

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f
    }()

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(Self.timeFormatter.string(from: slot.dateTime))
                    .font(.system(size: fontSize, weight: .medium))
                    .foregroundColor(.primary)
                Text("15 minutes")
                    .font(.system(size: fontSize - 3))
                    .foregroundColor(.secondary)
            }
            Spacer()
            if isMyBooking {
                Button { showCancelConfirm = true } label: {
                    Text("Cancel")
                        .font(.system(size: fontSize - 2, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.red)
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)
            } else if slot.isBooked {
                Text("Booked")
                    .font(.system(size: fontSize - 2, weight: .semibold))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color(.systemFill))
                    .cornerRadius(8)
            } else {
                Button(action: onTap) {
                    Text("Available")
                        .font(.system(size: fontSize - 2, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.accentColor)
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(12)
        .confirmationDialog(
            "Cancel your confession appointment?",
            isPresented: $showCancelConfirm,
            titleVisibility: .visible
        ) {
            Button("Cancel Appointment", role: .destructive) { onCancel() }
            Button("Keep Appointment", role: .cancel) {}
        }
    }
}

// MARK: - Booking Sheet

private struct BookingSheet: View {
    let slot: ConfessionSlot
    let store: ConfessionStore
    let fontSize: Double
    let onBooked: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var phone = ""
    @State private var isBooking = false
    @State private var isSuccess = false
    @State private var errorMessage = ""

    private static let fullFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .full
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 8) {
                        Image(systemName: "clock.badge.checkmark.fill")
                            .font(.system(size: 48))
                            .foregroundColor(.accentColor)
                        Text(Self.fullFormatter.string(from: slot.dateTime))
                            .font(.system(size: fontSize, weight: .semibold))
                            .multilineTextAlignment(.center)
                        Text("15-minute confession appointment")
                            .font(.system(size: fontSize - 2))
                            .foregroundColor(.secondary)
                    }
                    .padding(.top, 8)

                    if isSuccess {
                        VStack(spacing: 12) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 52))
                                .foregroundColor(.green)
                            Text("Appointment Confirmed")
                                .font(.system(size: fontSize + 1, weight: .bold))
                            Text("Your confession appointment has been booked. May God bless you.")
                                .font(.system(size: fontSize - 1))
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.top, 20)
                    } else {
                        VStack(spacing: 14) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Your Name")
                                    .font(.system(size: fontSize - 2, weight: .medium))
                                    .foregroundColor(.secondary)
                                TextField("Full name", text: $name)
                                    .font(.system(size: fontSize))
                                    .padding(12)
                                    .background(Color(.systemGroupedBackground))
                                    .cornerRadius(10)
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text("Phone Number")
                                    .font(.system(size: fontSize - 2, weight: .medium))
                                    .foregroundColor(.secondary)
                                TextField("(555) 000-0000", text: $phone)
                                    .font(.system(size: fontSize))
                                    .keyboardType(.phonePad)
                                    .padding(12)
                                    .background(Color(.systemGroupedBackground))
                                    .cornerRadius(10)
                            }

                            if !errorMessage.isEmpty {
                                HStack(spacing: 8) {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .foregroundColor(.red)
                                    Text(errorMessage)
                                        .font(.system(size: fontSize - 2))
                                        .foregroundColor(.red)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }

                            Button(action: confirmBooking) {
                                Group {
                                    if isBooking {
                                        ProgressView().progressViewStyle(.circular).tint(.white)
                                    } else {
                                        Text("Confirm Booking")
                                            .font(.system(size: fontSize, weight: .semibold))
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .frame(height: 50)
                                .background(canBook ? Color.accentColor : Color.gray)
                                .foregroundColor(.white)
                                .cornerRadius(12)
                            }
                            .disabled(!canBook)
                        }
                    }
                }
                .padding(24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Book Appointment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private var canBook: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty &&
        !phone.trimmingCharacters(in: .whitespaces).isEmpty &&
        !isBooking
    }

    private func confirmBooking() {
        errorMessage = ""
        isBooking = true
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let trimmedPhone = phone.trimmingCharacters(in: .whitespaces)
        store.book(slot: slot, name: trimmedName, phone: trimmedPhone) { error in
            isBooking = false
            if let error {
                errorMessage = error.localizedDescription
            } else {
                onBooked(slot.id)
                notifyPriest(name: trimmedName, phone: trimmedPhone)
                isSuccess = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                    dismiss()
                }
            }
        }
    }

    private func notifyPriest(name: String, phone: String) {
        guard let url = URL(string: "https://api.media-d35.workers.dev") else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: [
            "service": "confessionEmail",
            "name": name,
            "phone": phone,
            "dateTime": Self.fullFormatter.string(from: slot.dateTime)
        ])
        URLSession.shared.dataTask(with: req) { _, _, _ in }.resume()
    }
}

// MARK: - Admin Confessions View

struct AdminConfessionsView: View {
    @AppStorage("appFontSize") private var fontSize: Double = 16
    @State private var slots: [ConfessionSlot] = []
    @State private var showAddSheet = false
    @State private var listener: ListenerRegistration?

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Button { showAddSheet = true } label: {
                    Label("Add Availability", systemImage: "plus.circle.fill")
                        .font(.system(size: fontSize, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(Color.accentColor)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }

                if slots.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "clock.badge.xmark")
                            .font(.system(size: 44))
                            .foregroundColor(.secondary)
                        Text("No upcoming slots")
                            .font(.system(size: fontSize))
                            .foregroundColor(.secondary)
                    }
                    .padding(.top, 40)
                } else {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Upcoming Slots")
                            .font(.system(size: fontSize, weight: .semibold))
                            .padding(.horizontal, 4)

                        ForEach(slots) { slot in
                            AdminSlotRow(slot: slot, fontSize: fontSize) {
                                deleteSlot(slot)
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Confession Schedule")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAddSheet) {
            AddAvailabilitySheet(fontSize: fontSize, isPresented: $showAddSheet)
        }
        .onAppear { startListening() }
        .onDisappear { listener?.remove() }
    }

    private func startListening() {
        let now = Timestamp(date: Date())
        listener = Firestore.firestore()
            .collection("confession_slots")
            .whereField("dateTime", isGreaterThanOrEqualTo: now)
            .order(by: "dateTime")
            .addSnapshotListener { snapshot, _ in
                guard let snapshot else { return }
                slots = snapshot.documents.compactMap { doc in
                    guard let ts = doc["dateTime"] as? Timestamp else { return nil }
                    return ConfessionSlot(
                        id: doc.documentID,
                        dateTime: ts.dateValue(),
                        isBooked: doc["isBooked"] as? Bool ?? false,
                        bookedName: doc["bookedName"] as? String ?? "",
                        bookedPhone: doc["bookedPhone"] as? String ?? ""
                    )
                }
            }
    }

    private func deleteSlot(_ slot: ConfessionSlot) {
        Firestore.firestore().collection("confession_slots").document(slot.id).delete()
    }
}

// MARK: - Admin Slot Row

private struct AdminSlotRow: View {
    let slot: ConfessionSlot
    let fontSize: Double
    let onDelete: () -> Void

    private static let slotFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Self.slotFormatter.string(from: slot.dateTime))
                    .font(.system(size: fontSize - 1, weight: .medium))
                if slot.isBooked {
                    Text("\(slot.bookedName) · \(slot.bookedPhone)")
                        .font(.system(size: fontSize - 3))
                        .foregroundColor(.secondary)
                }
            }
            Spacer()
            Text(slot.isBooked ? "Booked" : "Open")
                .font(.system(size: fontSize - 2, weight: .semibold))
                .foregroundColor(slot.isBooked ? .orange : .green)
            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash")
                    .foregroundColor(.red)
            }
            .buttonStyle(.borderless)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(12)
    }
}

// MARK: - Add Availability Sheet

struct AddAvailabilitySheet: View {
    let fontSize: Double
    @Binding var isPresented: Bool

    @State private var selectedDate = Date()
    @State private var startTime = Date()
    @State private var endTime = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
    @State private var isSaving = false
    @State private var errorMessage = ""

    private var slotsPreview: Int {
        let cal = Calendar.current
        let startComponents = cal.dateComponents([.hour, .minute], from: startTime)
        let endComponents = cal.dateComponents([.hour, .minute], from: endTime)
        let startMinutes = (startComponents.hour ?? 0) * 60 + (startComponents.minute ?? 0)
        let endMinutes = (endComponents.hour ?? 0) * 60 + (endComponents.minute ?? 0)
        let diff = endMinutes - startMinutes
        return max(0, diff / 15)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Date")
                            .font(.system(size: fontSize - 2, weight: .medium))
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 4)
                        DatePicker("", selection: $selectedDate, displayedComponents: .date)
                            .datePickerStyle(.graphical)
                            .labelsHidden()
                    }
                    .padding(18)
                    .background(Color(.secondarySystemGroupedBackground))
                    .cornerRadius(14)

                    VStack(alignment: .leading, spacing: 14) {
                        Text("Time Range")
                            .font(.system(size: fontSize - 2, weight: .medium))
                            .foregroundColor(.secondary)

                        HStack {
                            Text("Start")
                                .font(.system(size: fontSize))
                            Spacer()
                            DatePicker("", selection: $startTime, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }

                        HStack {
                            Text("End")
                                .font(.system(size: fontSize))
                            Spacer()
                            DatePicker("", selection: $endTime, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }

                        if slotsPreview > 0 {
                            Text("This will create \(slotsPreview) slot\(slotsPreview == 1 ? "" : "s") of 15 minutes each.")
                                .font(.system(size: fontSize - 2))
                                .foregroundColor(.accentColor)
                        } else {
                            Text("End time must be after start time.")
                                .font(.system(size: fontSize - 2))
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(18)
                    .background(Color(.secondarySystemGroupedBackground))
                    .cornerRadius(14)

                    if !errorMessage.isEmpty {
                        Text(errorMessage)
                            .font(.system(size: fontSize - 2))
                            .foregroundColor(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                    }

                    Button(action: saveSlots) {
                        Group {
                            if isSaving {
                                ProgressView().progressViewStyle(.circular).tint(.white)
                            } else {
                                Text(slotsPreview > 0 ? "Add \(slotsPreview) Slot\(slotsPreview == 1 ? "" : "s")" : "Add Slots")
                                    .font(.system(size: fontSize, weight: .semibold))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(slotsPreview == 0 ? Color.gray : Color.accentColor)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                    }
                    .disabled(slotsPreview == 0 || isSaving)
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Add Availability")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { isPresented = false }
                }
            }
        }
    }

    private func saveSlots() {
        guard slotsPreview > 0 else { return }
        errorMessage = ""
        isSaving = true

        let cal = Calendar.current
        let dateComponents = cal.dateComponents([.year, .month, .day], from: selectedDate)
        let startComponents = cal.dateComponents([.hour, .minute], from: startTime)
        let endComponents = cal.dateComponents([.hour, .minute], from: endTime)

        guard var current = cal.date(from: DateComponents(
            year: dateComponents.year, month: dateComponents.month, day: dateComponents.day,
            hour: startComponents.hour, minute: startComponents.minute
        )),
        let slotEnd = cal.date(from: DateComponents(
            year: dateComponents.year, month: dateComponents.month, day: dateComponents.day,
            hour: endComponents.hour, minute: endComponents.minute
        )) else {
            errorMessage = "Could not build date from selection."
            isSaving = false
            return
        }

        let db = Firestore.firestore()
        let batch = db.batch()

        while current < slotEnd {
            let ref = db.collection("confession_slots").document()
            batch.setData([
                "dateTime": Timestamp(date: current),
                "isBooked": false,
                "bookedName": "",
                "bookedPhone": "",
                "createdAt": FieldValue.serverTimestamp()
            ], forDocument: ref)
            current = cal.date(byAdding: .minute, value: 15, to: current) ?? current
        }

        batch.commit { error in
            isSaving = false
            if let error {
                errorMessage = error.localizedDescription
            } else {
                isPresented = false
            }
        }
    }
}
