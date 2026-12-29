import SwiftUI
import FirebaseAuth
import FirebaseFirestore
import Combine
import UserNotifications

// MARK: - Confession Reminder

private enum ConfessionReminder {
    /// Used by versions that kept a single reminder for all bookings.
    private static let legacyIdentifier = "confessionReminder"

    private static func identifier(for slotID: String) -> String { "confessionReminder_\(slotID)" }

    static func schedule(for date: Date, slotID: String) {
        let identifier = identifier(for: slotID)
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            center.removePendingNotificationRequests(withIdentifiers: [identifier])

            guard let fireTime = Calendar.current.date(byAdding: .hour, value: -1, to: date),
                  fireTime > Date() else { return }

            let content = UNMutableNotificationContent()
            content.title = "Confession Reminder"
            content.body  = "Your confession appointment is in 1 hour."
            content.sound = .default

            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireTime)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
            center.add(request)
        }
    }

    static func cancel(slotID: String, includingLegacy: Bool) {
        let ids = [identifier(for: slotID)] + (includingLegacy ? [legacyIdentifier] : [])
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }
}

// MARK: - Shared Helpers

/// Asks the worker to email the priest about a booking change. The worker checks the
/// caller's ID token against the slot's `bookedBy` / `cancelledBy` before sending.
/// Tries twice. False means the church was not told: this email is the only place the name and phone go.
private func sendConfessionEmail(service: String, slot: ConfessionSlot, name: String, phone: String) async -> Bool {
    for attempt in 1...2 {
        if attempt > 1 { try? await Task.sleep(for: .seconds(2)) }
        let token = try? await Auth.auth().currentUser?.getIDToken()
        var request = await WorkerClient.request(payload: [
            "service": service,
            "slotId": slot.id,
            "token": token ?? "",
            "name": name,
            "phone": phone,
            "dateTime": fullDateFormatter.string(from: slot.dateTime)
        ])
        request.timeoutInterval = 15
        if let (_, response) = try? await URLSession.shared.data(for: request),
           (response as? HTTPURLResponse)?.statusCode == 200 { return true }
    }
    return false
}

/// Booker name and phone live in the Keychain, not UserDefaults.
private enum BookerContact {
    static let nameKey = "myBookedName"
    static let phoneKey = "myBookedPhone"

    static func save(name: String, phone: String) {
        KeychainStore.set(name, for: nameKey)
        KeychainStore.set(phone, for: phoneKey)
    }

    static func load() -> (name: String, phone: String) {
        // Fall back to values saved by older app versions, then clear them from UserDefaults.
        let defaults = UserDefaults.standard
        let name = KeychainStore.string(for: nameKey) ?? defaults.string(forKey: nameKey) ?? ""
        let phone = KeychainStore.string(for: phoneKey) ?? defaults.string(forKey: phoneKey) ?? ""
        defaults.removeObject(forKey: nameKey)
        defaults.removeObject(forKey: phoneKey)
        return (name, phone)
    }

    static func clear() {
        KeychainStore.remove(nameKey)
        KeychainStore.remove(phoneKey)
        UserDefaults.standard.removeObject(forKey: nameKey)
        UserDefaults.standard.removeObject(forKey: phoneKey)
    }
}

/// Confession times are at the church, so they are created and shown in its time zone, not the phone's.
let churchCalendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Chicago") ?? .current
    return calendar
}()

/// Creates the slots the schedules call for that don't exist yet, and reports how many were added.
/// Fails when offline: without the server's list we can't tell which slots exist.
private func createMissingSlots(for schedules: [RecurringSchedule], from start: Date, through end: Date,
                                completion: @escaping (Int, Error?) -> Void) {
    let db = Firestore.firestore()
    let collection = db.collection("confession_slots")
    collection
        .whereField("dateTime", isGreaterThanOrEqualTo: Timestamp(date: start))
        .whereField("dateTime", isLessThanOrEqualTo: Timestamp(date: end))
        .getDocuments(source: .server) { snapshot, error in
            guard let snapshot else { return completion(0, error) }
            let existing = snapshot.documents.compactMap { ($0["dateTime"] as? Timestamp)?.dateValue() }
            let missing = RecurringSchedule.missingSlots(for: schedules, existing: existing, from: start, through: end)
            guard !missing.isEmpty else { return completion(0, nil) }

            // The time is the document ID, so two admins adding slots at once can't create the same time twice.
            db.runTransaction({ transaction, errorPointer -> Any? in
                do {
                    let new = try missing
                        .map { (date: $0, ref: collection.document(String(Int($0.timeIntervalSince1970)))) }
                        .filter { try !transaction.getDocument($0.ref).exists }
                    for slot in new { transaction.setData(emptySlotData(for: slot.date), forDocument: slot.ref) }
                    return new.count
                } catch {
                    errorPointer?.pointee = error as NSError
                    return nil
                }
            }) { count, error in
                completion(count as? Int ?? 0, error)
            }
        }
}

private func emptySlotData(for date: Date) -> [String: Any] {
    [
        "dateTime": Timestamp(date: date),
        "isBooked": false,
        "bookedName": "",
        "bookedPhone": "",
        "createdAt": FieldValue.serverTimestamp()
    ]
}

private let fullDateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateStyle = .full
    f.timeStyle = .short
    f.timeZone = churchCalendar.timeZone
    return f
}()

// MARK: - Model

struct ConfessionSlot: Identifiable {
    let id: String
    let dateTime: Date
    var isBooked: Bool
    var bookedName: String
    var bookedPhone: String
    let bookedBy: String?

    init?(document doc: QueryDocumentSnapshot) {
        guard let ts = doc["dateTime"] as? Timestamp else { return nil }
        id = doc.documentID
        dateTime = ts.dateValue()
        isBooked = doc["isBooked"] as? Bool ?? false
        bookedName = doc["bookedName"] as? String ?? ""
        bookedPhone = doc["bookedPhone"] as? String ?? ""
        bookedBy = doc["bookedBy"] as? String
    }
}

struct RecurringSchedule: Identifiable {
    let id: String
    let dayOfWeek: Int  // 1=Sunday … 7=Saturday (matches Calendar.component(.weekday))
    let startHour: Int
    let startMinute: Int
    let endHour: Int
    let endMinute: Int

    private static let dayNames = ["Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"]
    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "h:mm a"; return f
    }()

    var dayName: String { Self.dayNames[(dayOfWeek - 1) % 7] }

    var timeRangeString: String {
        let cal = Calendar.current
        let s = cal.date(from: DateComponents(hour: startHour, minute: startMinute)) ?? Date()
        let e = cal.date(from: DateComponents(hour: endHour, minute: endMinute)) ?? Date()
        return "\(Self.timeFormatter.string(from: s)) – \(Self.timeFormatter.string(from: e))"
    }

    var slotCount: Int {
        max(0, ((endHour * 60 + endMinute) - (startHour * 60 + startMinute)) / 15)
    }

    /// Slot times the schedules call for that aren't in `existing`. `existing` must cover the
    /// whole range from `now` through `end`, so nothing is returned outside it.
    static func missingSlots(for schedules: [RecurringSchedule], existing: [Date],
                             from now: Date, through end: Date) -> [Date] {
        let cal = churchCalendar
        var existingMinutes = Set(existing.map { Int($0.timeIntervalSinceReferenceDate / 60) })
        var missing: [Date] = []
        for schedule in schedules {
            var cursor = now
            while cursor <= end {
                if cal.component(.weekday, from: cursor) == schedule.dayOfWeek {
                    let parts = cal.dateComponents([.year, .month, .day], from: cursor)
                    var slotTime = cal.date(from: DateComponents(
                        year: parts.year, month: parts.month, day: parts.day,
                        hour: schedule.startHour, minute: schedule.startMinute
                    )) ?? cursor
                    let endTime = cal.date(from: DateComponents(
                        year: parts.year, month: parts.month, day: parts.day,
                        hour: schedule.endHour, minute: schedule.endMinute
                    )) ?? cursor
                    // Only whole 15-minute slots, matching the count shown to the admin.
                    while slotTime.addingTimeInterval(15 * 60) <= endTime {
                        if slotTime > now && slotTime <= end {
                            let key = Int(slotTime.timeIntervalSinceReferenceDate / 60)
                            if existingMinutes.insert(key).inserted {
                                missing.append(slotTime)
                            }
                        }
                        slotTime = cal.date(byAdding: .minute, value: 15, to: slotTime) ?? slotTime
                    }
                }
                cursor = cal.date(byAdding: .day, value: 1, to: cursor) ?? cursor
            }
        }
        return missing
    }
}

// MARK: - Store

class ConfessionStore: ObservableObject {
    @Published var slots: [ConfessionSlot] = []
    private var listener: ListenerRegistration?

    func startListening() {
        stopListening()
        let now = Date()
        let endOfMonth = Calendar.current.dateInterval(of: .month, for: now)?.end ?? now

        listener = Firestore.firestore()
            .collection("confession_slots")
            .whereField("dateTime", isGreaterThanOrEqualTo: Timestamp(date: now))
            .whereField("dateTime", isLessThan: Timestamp(date: endOfMonth))
            .order(by: "dateTime")
            .addSnapshotListener { [weak self] snapshot, _ in
                guard let snapshot else { return }
                let slots = snapshot.documents.compactMap { ConfessionSlot(document: $0) }
                DispatchQueue.main.async {
                    self?.slots = slots
                }
            }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
    }

    /// Books a slot in a transaction so two people can't take the same slot,
    /// recording the caller's uid so only they can cancel it.
    func book(slot: ConfessionSlot, completion: @escaping (Error?) -> Void) {
        Task {
            let uid: String
            do {
                uid = try await AuthSession.currentUser().uid
            } catch {
                await MainActor.run { completion(error) }
                return
            }
            let db = Firestore.firestore()
            let ref = db.collection("confession_slots").document(slot.id)
            db.runTransaction({ transaction, errorPointer -> Any? in
                let snapshot: DocumentSnapshot
                do {
                    snapshot = try transaction.getDocument(ref)
                } catch let error as NSError {
                    errorPointer?.pointee = error
                    return nil
                }
                if snapshot.get("isBooked") as? Bool == true {
                    errorPointer?.pointee = NSError(
                        domain: "Confession", code: 409,
                        userInfo: [NSLocalizedDescriptionKey: "Sorry, this slot was just taken. Please choose another time."]
                    )
                    return nil
                }
                transaction.updateData(["isBooked": true, "bookedBy": uid], forDocument: ref)
                return nil
            }) { _, error in
                completion(error)
            }
        }
    }

    func cancel(slot: ConfessionSlot, completion: @escaping (Error?) -> Void) {
        guard let uid = Auth.auth().currentUser?.uid else {
            completion(NSError(domain: "Confession", code: 401,
                               userInfo: [NSLocalizedDescriptionKey: "Unable to verify your booking."]))
            return
        }
        // A transaction fails when offline; a plain update would wait silently and never report back.
        let db = Firestore.firestore()
        let ref = db.collection("confession_slots").document(slot.id)
        db.runTransaction({ transaction, _ -> Any? in
            transaction.updateData([
                "isBooked": false,
                "bookedBy": FieldValue.delete(),
                "cancelledBy": uid
            ], forDocument: ref)
            return nil
        }) { _, error in
            completion(error)
        }
    }
}

// MARK: - User-Facing View

struct ConfessionsView: View {
    @AppStorage("appFontSize") private var fontSize: Double = 16
    @AppStorage("myBookedSlotID") private var myBookedSlotID: String = ""
    @StateObject private var store = ConfessionStore()
    @State private var selectedSlot: ConfessionSlot?
    @State private var showCancelError = false
    @State private var showCancelNotSent = false

    /// Matched by account, so someone with two bookings can see and cancel both.
    private func isMine(_ slot: ConfessionSlot) -> Bool {
        guard slot.isBooked else { return false }
        if slot.id == myBookedSlotID { return true }
        guard let bookedBy = slot.bookedBy else { return false }
        return bookedBy == Auth.auth().currentUser?.uid
    }

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMM d"
        f.timeZone = churchCalendar.timeZone
        return f
    }()

    private var slotsByDate: [(String, [ConfessionSlot])] {
        let grouped = Dictionary(grouping: store.slots) {
            Self.dayFormatter.string(from: $0.dateTime)
        }
        return grouped
            .map { ($0.key, $0.value.sorted { $0.dateTime < $1.dateTime }) }
            .sorted { ($0.1.first?.dateTime ?? .distantFuture) < ($1.1.first?.dateTime ?? .distantFuture) }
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
                                    isMyBooking: isMine(slot)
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
            BookingSheet(slot: slot, store: store, fontSize: fontSize) { myBookedSlotID = $0 }
        }
        .alert("Couldn't Cancel", isPresented: $showCancelError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your appointment is still booked. Please check your connection and try again, or contact the church.")
        }
        .alert("Appointment Cancelled", isPresented: $showCancelNotSent) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("We couldn't let the church know automatically. Please contact the church to tell them.")
        }
        .onAppear { store.startListening() }
        .onDisappear { store.stopListening() }
    }

    private func cancelBooking(slot: ConfessionSlot) {
        let contact = BookerContact.load()
        store.cancel(slot: slot) { error in
            guard error == nil else {
                showCancelError = true
                return
            }
            let wasLatestBooking = slot.id == myBookedSlotID
            if wasLatestBooking { myBookedSlotID = "" }
            // Keep the contact details while another booking may still need them.
            if !store.slots.contains(where: { $0.id != slot.id && isMine($0) }) { BookerContact.clear() }
            ConfessionReminder.cancel(slotID: slot.id, includingLegacy: wasLatestBooking)
            Task {
                let sent = await sendConfessionEmail(service: "confessionCancellation", slot: slot,
                                                     name: contact.name, phone: contact.phone)
                if !sent { showCancelNotSent = true }
            }
        }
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
        f.timeZone = churchCalendar.timeZone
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
    @State private var churchWasTold = true
    @State private var errorMessage = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 8) {
                        Image(systemName: "clock.badge.checkmark.fill")
                            .font(.system(size: 48))
                            .foregroundColor(.accentColor)
                        Text(fullDateFormatter.string(from: slot.dateTime))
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
                            if !churchWasTold {
                                Text("We couldn't send your name and phone number to the church. Please contact the church so they know this appointment is yours.")
                                    .font(.system(size: fontSize - 1, weight: .semibold))
                                    .foregroundColor(.red)
                                    .multilineTextAlignment(.center)
                            }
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
                        .disabled(isBooking)
                }
            }
        }
        // Closing now would hide whether the church got the details.
        .interactiveDismissDisabled(isBooking)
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
        store.book(slot: slot) { error in
            if let error {
                isBooking = false
                errorMessage = error.localizedDescription
            } else {
                BookerContact.save(name: trimmedName, phone: trimmedPhone)
                onBooked(slot.id)
                ConfessionReminder.schedule(for: slot.dateTime, slotID: slot.id)
                Task {
                    churchWasTold = await sendConfessionEmail(service: "confessionEmail", slot: slot,
                                                              name: trimmedName, phone: trimmedPhone)
                    isBooking = false
                    isSuccess = true
                    guard churchWasTold else { return } // leave the message up until they close it
                    try? await Task.sleep(for: .seconds(2.5))
                    dismiss()
                }
            }
        }
    }
}

// MARK: - Admin Confessions View

struct AdminConfessionsView: View {
    @AppStorage("appFontSize") private var fontSize: Double = 16
    @State private var slots: [ConfessionSlot] = []
    @State private var recurringSchedules: [RecurringSchedule] = []
    @State private var showAddSheet = false
    @State private var showAddRecurringSheet = false
    @State private var slotsListener: ListenerRegistration?
    @State private var recurringListener: ListenerRegistration?

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                HStack(spacing: 12) {
                    Button { showAddSheet = true } label: {
                        Label("One-Time", systemImage: "plus.circle.fill")
                            .font(.system(size: fontSize - 1, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(Color.accentColor)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                    Button { showAddRecurringSheet = true } label: {
                        Label("Recurring", systemImage: "repeat.circle.fill")
                            .font(.system(size: fontSize - 1, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(Color.indigo)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                }

                if !recurringSchedules.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Recurring Schedules")
                            .font(.system(size: fontSize, weight: .semibold))
                            .padding(.horizontal, 4)
                        ForEach(recurringSchedules) { schedule in
                            RecurringScheduleRow(schedule: schedule, fontSize: fontSize) {
                                deleteRecurring(schedule)
                            }
                        }
                    }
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
        .sheet(isPresented: $showAddRecurringSheet) {
            AddRecurringSheet(fontSize: fontSize, isPresented: $showAddRecurringSheet)
        }
        .onAppear {
            startSlotsListener()
            startRecurringListener()
        }
        .onDisappear {
            slotsListener?.remove()
            recurringListener?.remove()
        }
    }

    private func startSlotsListener() {
        let now = Timestamp(date: Date())
        slotsListener = Firestore.firestore()
            .collection("confession_slots")
            .whereField("dateTime", isGreaterThanOrEqualTo: now)
            .order(by: "dateTime")
            .addSnapshotListener { snapshot, _ in
                guard let snapshot else { return }
                let fetched = snapshot.documents.compactMap { ConfessionSlot(document: $0) }
                DispatchQueue.main.async { slots = fetched }
            }
    }

    private func startRecurringListener() {
        recurringListener = Firestore.firestore()
            .collection("confession_recurring")
            .order(by: "dayOfWeek")
            .addSnapshotListener { snapshot, _ in
                guard let snapshot else { return }
                // A local write fires this twice (before and after the server confirms it);
                // generate only on the confirmed one, or every new slot is created twice.
                let isConfirmed = !snapshot.metadata.hasPendingWrites
                let schedules = snapshot.documents.compactMap { doc in
                    RecurringSchedule(
                        id: doc.documentID,
                        dayOfWeek:   doc["dayOfWeek"]   as? Int ?? 1,
                        startHour:   doc["startHour"]   as? Int ?? 0,
                        startMinute: doc["startMinute"] as? Int ?? 0,
                        endHour:     doc["endHour"]     as? Int ?? 0,
                        endMinute:   doc["endMinute"]   as? Int ?? 0
                    )
                }
                DispatchQueue.main.async {
                    recurringSchedules = schedules
                    if isConfirmed { generateSlotsFromRecurring(schedules) }
                }
            }
    }

    private func generateSlotsFromRecurring(_ schedules: [RecurringSchedule]) {
        guard !schedules.isEmpty else { return }
        let now = Date()
        guard let fourWeeksOut = churchCalendar.date(byAdding: .weekOfYear, value: 4, to: now) else { return }
        createMissingSlots(for: schedules, from: now, through: fourWeeksOut) { _, _ in }
    }

    private func deleteSlot(_ slot: ConfessionSlot) {
        Firestore.firestore().collection("confession_slots").document(slot.id).delete()
    }

    private func deleteRecurring(_ schedule: RecurringSchedule) {
        Firestore.firestore().collection("confession_recurring").document(schedule.id).delete()
    }
}

// MARK: - Admin Slot Row

private struct AdminSlotRow: View {
    let slot: ConfessionSlot
    let fontSize: Double
    let onDelete: () -> Void

    @State private var showDeleteConfirm = false

    private static let slotFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        f.timeZone = churchCalendar.timeZone
        return f
    }()

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Self.slotFormatter.string(from: slot.dateTime))
                    .font(.system(size: fontSize - 1, weight: .medium))
                if slot.isBooked {
                    Text(slot.bookedName.isEmpty ? "Booked" : "\(slot.bookedName) · \(slot.bookedPhone)")
                        .font(.system(size: fontSize - 3))
                        .foregroundColor(.secondary)
                }
            }
            Spacer()
            Text(slot.isBooked ? "Booked" : "Open")
                .font(.system(size: fontSize - 2, weight: .semibold))
                .foregroundColor(slot.isBooked ? .orange : .green)
            Button(role: .destructive) { showDeleteConfirm = true } label: {
                Image(systemName: "trash")
                    .foregroundColor(.red)
            }
            .buttonStyle(.borderless)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground))
        .cornerRadius(12)
        .confirmationDialog(slot.isBooked ? "Delete a booked appointment?" : "Delete this time?",
                            isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button(slot.isBooked ? "Delete Appointment" : "Delete Time", role: .destructive, action: onDelete)
            Button("Keep", role: .cancel) {}
        } message: {
            if slot.isBooked {
                Text("The app will not tell the person who booked it. Contact them first; their name and phone number are in the booking email.")
            }
        }
    }
}

// MARK: - Recurring Schedule Row

private struct RecurringScheduleRow: View {
    let schedule: RecurringSchedule
    let fontSize: Double
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Every \(schedule.dayName)")
                    .font(.system(size: fontSize - 1, weight: .medium))
                Text(schedule.timeRangeString)
                    .font(.system(size: fontSize - 3))
                    .foregroundColor(.secondary)
                Text("\(schedule.slotCount) slot\(schedule.slotCount == 1 ? "" : "s") · 15 min each")
                    .font(.system(size: fontSize - 3))
                    .foregroundColor(.secondary)
            }
            Spacer()
            Image(systemName: "repeat")
                .font(.system(size: fontSize - 2))
                .foregroundColor(.indigo)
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
        let s = cal.dateComponents([.hour, .minute], from: startTime)
        let e = cal.dateComponents([.hour, .minute], from: endTime)
        return max(0, ((e.hour ?? 0) * 60 + (e.minute ?? 0)) - ((s.hour ?? 0) * 60 + (s.minute ?? 0))) / 15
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
                            Text("Start").font(.system(size: fontSize))
                            Spacer()
                            DatePicker("", selection: $startTime, displayedComponents: .hourAndMinute).labelsHidden()
                        }
                        HStack {
                            Text("End").font(.system(size: fontSize))
                            Spacer()
                            DatePicker("", selection: $endTime, displayedComponents: .hourAndMinute).labelsHidden()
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

        // The pickers show the phone's clock; what the admin picked is meant as church time.
        let cal = Calendar.current
        let startParts = cal.dateComponents([.hour, .minute], from: startTime)
        let endParts = cal.dateComponents([.hour, .minute], from: endTime)
        guard let dayStart = churchCalendar.date(from: cal.dateComponents([.year, .month, .day], from: selectedDate)),
              let dayEnd = churchCalendar.date(byAdding: .day, value: 1, to: dayStart), dayEnd > Date() else {
            errorMessage = "Choose today or a later date."
            isSaving = false
            return
        }
        let oneDay = RecurringSchedule(
            id: "", dayOfWeek: churchCalendar.component(.weekday, from: dayStart),
            startHour: startParts.hour ?? 0, startMinute: startParts.minute ?? 0,
            endHour: endParts.hour ?? 0, endMinute: endParts.minute ?? 0
        )
        createMissingSlots(for: [oneDay], from: max(Date(), dayStart), through: dayEnd) { added, error in
            isSaving = false
            if let error {
                errorMessage = error.localizedDescription
            } else if added == 0 {
                errorMessage = "Nothing was added. These times already exist or have passed."
            } else {
                isPresented = false
            }
        }
    }
}

// MARK: - Add Recurring Sheet

struct AddRecurringSheet: View {
    let fontSize: Double
    @Binding var isPresented: Bool

    private static let days = ["Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"]
    @State private var selectedDayIndex = 6  // Saturday default
    @State private var startTime = Calendar.current.date(from: DateComponents(hour: 17, minute: 0)) ?? Date()
    @State private var endTime   = Calendar.current.date(from: DateComponents(hour: 18, minute: 0)) ?? Date()
    @State private var isSaving = false
    @State private var errorMessage = ""

    private var slotsPreview: Int {
        let cal = Calendar.current
        let s = cal.dateComponents([.hour, .minute], from: startTime)
        let e = cal.dateComponents([.hour, .minute], from: endTime)
        return max(0, ((e.hour ?? 0) * 60 + (e.minute ?? 0)) - ((s.hour ?? 0) * 60 + (s.minute ?? 0))) / 15
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Day of Week")
                            .font(.system(size: fontSize - 2, weight: .medium))
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 4)
                        Picker("Day", selection: $selectedDayIndex) {
                            ForEach(0..<Self.days.count, id: \.self) { i in
                                Text(Self.days[i]).tag(i)
                            }
                        }
                        .pickerStyle(.wheel)
                        .frame(height: 120)
                        .clipped()
                    }
                    .padding(18)
                    .background(Color(.secondarySystemGroupedBackground))
                    .cornerRadius(14)

                    VStack(alignment: .leading, spacing: 14) {
                        Text("Time Range")
                            .font(.system(size: fontSize - 2, weight: .medium))
                            .foregroundColor(.secondary)
                        HStack {
                            Text("Start").font(.system(size: fontSize))
                            Spacer()
                            DatePicker("", selection: $startTime, displayedComponents: .hourAndMinute).labelsHidden()
                        }
                        HStack {
                            Text("End").font(.system(size: fontSize))
                            Spacer()
                            DatePicker("", selection: $endTime, displayedComponents: .hourAndMinute).labelsHidden()
                        }
                        if slotsPreview > 0 {
                            Text("Creates \(slotsPreview) slot\(slotsPreview == 1 ? "" : "s") of 15 min each, every \(Self.days[selectedDayIndex]).")
                                .font(.system(size: fontSize - 2))
                                .foregroundColor(.indigo)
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

                    Button(action: save) {
                        Group {
                            if isSaving {
                                ProgressView().progressViewStyle(.circular).tint(.white)
                            } else {
                                Text(slotsPreview > 0 ? "Save Recurring Schedule" : "Save Schedule")
                                    .font(.system(size: fontSize, weight: .semibold))
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(slotsPreview == 0 ? Color.gray : Color.indigo)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                    }
                    .disabled(slotsPreview == 0 || isSaving)
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Add Recurring Schedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { isPresented = false }
                }
            }
        }
    }

    private func save() {
        guard slotsPreview > 0 else { return }
        errorMessage = ""
        isSaving = true
        let cal = Calendar.current
        let s = cal.dateComponents([.hour, .minute], from: startTime)
        let e = cal.dateComponents([.hour, .minute], from: endTime)

        Firestore.firestore().collection("confession_recurring").addDocument(data: [
            "dayOfWeek":   selectedDayIndex + 1,  // Calendar weekday: 1=Sun…7=Sat
            "startHour":   s.hour   ?? 0,
            "startMinute": s.minute ?? 0,
            "endHour":     e.hour   ?? 0,
            "endMinute":   e.minute ?? 0,
            "createdAt":   FieldValue.serverTimestamp()
        ]) { error in
            isSaving = false
            if let error {
                errorMessage = error.localizedDescription
            } else {
                isPresented = false
            }
        }
    }
}
