import SwiftUI
import SafariServices
import UIKit

// MARK: - Models

struct FamilyMember: Identifiable {
    let id = UUID()
    var name: String = ""
    var age: String = ""
    var role: String = "Select..."
    var email: String = ""
    var phone: String = ""
}

struct NewcomerFormData {
    var name: String = ""
    var address: String = ""
    var phone: String = ""
    var email: String = ""
    var gender: String = "Select..."
    var includeFamily: Bool = false
    var familyMembers: [FamilyMember] = []
}

// MARK: - Main View

struct NewComersForm: View {
    @AppStorage("appFontSize") private var fontSize: Double = 16
    @Environment(\.dismiss) private var dismiss

    @State private var form = NewcomerFormData()
    @State private var showThankYou = false
    @State private var isSubmitting = false
    @State private var showSubmitError = false

    var body: some View {
        Form {
            HeaderSection(fontSize: fontSize)
            PersonalInfoSection(form: $form, fontSize: fontSize)
            AdditionalInfoSection(gender: $form.gender, fontSize: fontSize)
            FamilySection(form: $form, fontSize: fontSize)
            SubmitSection(fontSize: fontSize, canSubmit: canSubmit, onSubmit: handleSubmit)
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollContentBackground(.hidden)
        .background(Color(.systemGroupedBackground))
        .navigationTitle("New Members")
        .toolbar { keyboardToolbar }
        .overlay { if showThankYou { ThankYouOverlay(fontSize: fontSize, onDismiss: handleDismiss) } }
        .disabled(isSubmitting)
        .alert("Couldn't Submit", isPresented: $showSubmitError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your form wasn't sent. Please check your connection and try again.")
        }
    }

    // MARK: - Actions

    /// The worker rejects forms without a name.
    private var canSubmit: Bool {
        !form.name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private func handleSubmit() {
        guard canSubmit, !isSubmitting else { return }
        isSubmitting = true
        Task {
            let succeeded = await submitForm(form)
            isSubmitting = false
            if succeeded {
                withAnimation(.easeInOut(duration: 0.3)) { showThankYou = true }
            } else {
                showSubmitError = true
            }
        }
    }

    private func handleDismiss() {
        withAnimation(.easeInOut(duration: 0.3)) { showThankYou = false }
        dismiss()
    }

    // MARK: - Keyboard Toolbar

    @ToolbarContentBuilder
    private var keyboardToolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .keyboard) {
            Spacer()
            Button("Done") { hideKeyboard() }
        }
    }
}

// MARK: - Sections

private struct HeaderSection: View {
    let fontSize: Double

    var body: some View {
        Section {
            VStack(spacing: 12) {
                Text("Welcome to the St. Julitta Family!")
                    .font(.system(size: fontSize + 4, weight: .semibold))
                    .multilineTextAlignment(.center)

                Image("img")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 147, height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.red, lineWidth: 1.5))

                Text("Please fill out your information below so we can get to know you better.")
                    .font(.system(size: fontSize))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
        }
        .formRowBackground()
    }
}

private struct PersonalInfoSection: View {
    @Binding var form: NewcomerFormData
    let fontSize: Double

    var body: some View {
        Section(header: Text("Personal Information").font(.headline)) {
            FormTextField("Full Name (Head of Household)", text: $form.name, fontSize: fontSize, capitalization: .words)
            FormTextField("Address", text: $form.address, fontSize: fontSize, capitalization: .words)
            PhoneField("Phone Number", phone: $form.phone, fontSize: fontSize)
            FormTextField("Email Address", text: $form.email, fontSize: fontSize, capitalization:.none, keyboard: .emailAddress)
        }
        .formRowBackground()
    }
}

private struct AdditionalInfoSection: View {
    @Binding var gender: String
    let fontSize: Double

    var body: some View {
        Section(header: Text("Additional Information").font(.headline)) {
            Menu {
                Button("Male") { gender = "Male" }
                Button("Female") { gender = "Female" }
            } label: {
                HStack {
                    Text("Gender")
                        .font(.system(size: fontSize))
                    Spacer()
                    Text(gender.isEmpty ? "Select" : gender)
                        .font(.system(size: fontSize))
                        .foregroundColor(.secondary)
                    Image(systemName: "chevron.down")
                        .foregroundColor(.gray)
                        .font(.system(size: 12))
                }
            }
            .font(.system(size: fontSize))
        }
        .formRowBackground()
    }
}

private struct FamilySection: View {
    @Binding var form: NewcomerFormData
    let fontSize: Double

    var body: some View {
        Section(header: Text("Family Information").font(.headline)) {
            Toggle("Add Family Members", isOn: $form.includeFamily)
                .font(.system(size: fontSize))
                .onChange(of: form.includeFamily) { _, isOn in
                    if isOn && form.familyMembers.isEmpty {
                        form.familyMembers.append(FamilyMember())
                    } else if !isOn {
                        form.familyMembers.removeAll()
                    }
                }

            if form.includeFamily {
                // Bind by identity, not index: an index binding crashes when a member is removed.
                ForEach($form.familyMembers) { $member in
                    FamilyMemberCard(
                        member: $member,
                        index: form.familyMembers.firstIndex { $0.id == member.id } ?? 0,
                        fontSize: fontSize,
                        onRemove: { [id = member.id] in form.familyMembers.removeAll { $0.id == id } }
                    )
                }

                Button {
                    form.familyMembers.append(FamilyMember())
                } label: {
                    Label("Add Family Member", systemImage: "plus.circle.fill")
                }
                .font(.system(size: fontSize, weight: .semibold))
            }
        }
        .formRowBackground()
    }
}

private struct SubmitSection: View {
    let fontSize: Double
    let canSubmit: Bool
    let onSubmit: () -> Void
    @State private var showPrivacy = false

    var body: some View {
        Section {
            Button(action: onSubmit) {
                Text("Submit")
                    .font(.system(size: fontSize, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(canSubmit ? Color.blue : Color.gray)
                    .foregroundColor(.white)
                    .cornerRadius(10)
            }
            .disabled(!canSubmit)

            if !canSubmit {
                Text("Enter your full name to submit.")
                    .font(.system(size: fontSize - 2))
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
            }

            HStack {
                Spacer()
                Button("Privacy Policy") { showPrivacy = true }
                    .font(.system(size: fontSize - 2))
                Spacer()
            }
            .padding(.top, 4)
        }
        .formRowBackground()
        .sheet(isPresented: $showPrivacy) {
            SafariView(url: URL(string: "https://www.stjulittapearland.org/privacy-policy")!)
                .ignoresSafeArea()
        }
    }
}

private struct SafariView: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }
    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

// MARK: - Reusable Components

private struct FamilyMemberCard: View {
    @Binding var member: FamilyMember
    let index: Int
    let fontSize: Double
    let onRemove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Member \(index + 2)")
                    .font(.system(size: fontSize, weight: .semibold))
                Spacer()
                Button(role: .destructive, action: onRemove) {
                    Image(systemName: "minus.circle.fill")
                        .foregroundColor(.red)
                        .font(.system(size: 18))
                }
                .buttonStyle(.borderless)
            }

            FormTextField("Member Name", text: $member.name, fontSize: fontSize, capitalization: .words)
            FormTextField("Age", text: $member.age, fontSize: fontSize, keyboard: .numberPad)

            Menu {
                Button("Spouse") { member.role = "Spouse" }
                Button("Son") { member.role = "Son" }
                Button("Daughter") { member.role = "Daughter" }
                Button("Other") { member.role = "Other" }
            } label: {
                HStack {
                    Text("Relationship")
                        .font(.system(size: fontSize))
                    Spacer()
                    Text(member.role.isEmpty ? "Select" : member.role)
                        .font(.system(size: fontSize))
                        .foregroundColor(.secondary)
                    Image(systemName: "chevron.down")
                        .foregroundColor(.gray)
                        .font(.system(size: 12))
                }
            }
            .font(.system(size: fontSize))

            PhoneField("Phone Number", phone: $member.phone, fontSize: fontSize)
            FormTextField("Email", text: $member.email, fontSize: fontSize, capitalization: .none, keyboard: .emailAddress)
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(10)
        .padding(.vertical, 4)
    }
}

private struct FormTextField: View {
    let placeholder: String
    @Binding var text: String
    let fontSize: Double
    var capitalization: UITextAutocapitalizationType = .sentences
    var keyboard: UIKeyboardType = .default

    init(_ placeholder: String, text: Binding<String>, fontSize: Double,
         capitalization: UITextAutocapitalizationType = .sentences,
         keyboard: UIKeyboardType = .default) {
        self.placeholder = placeholder
        self._text = text
        self.fontSize = fontSize
        self.capitalization = capitalization
        self.keyboard = keyboard
    }

    var body: some View {
        TextField(placeholder, text: $text)
            .font(.system(size: fontSize))
            .keyboardType(keyboard)
            .autocapitalization(capitalization)
    }
}

private struct PhoneField: View {
    let placeholder: String
    @Binding var phone: String
    let fontSize: Double

    init(_ placeholder: String, phone: Binding<String>, fontSize: Double) {
        self.placeholder = placeholder
        self._phone = phone
        self.fontSize = fontSize
    }

    var body: some View {
        TextField(placeholder, text: $phone)
            .font(.system(size: fontSize))
            .keyboardType(.numberPad)
            .onChange(of: phone) { _, newValue in
                let formatted = formatPhoneNumber(newValue.filter(\.isNumber))
                if phone != formatted { phone = formatted }
            }
    }

    private func formatPhoneNumber(_ digits: String) -> String {
        var result = ""
        for (i, digit) in digits.enumerated() {
            guard i < 10 else { break }
            if i == 0 { result += "(" }
            if i == 3 { result += ") " }
            if i == 6 { result += "-" }
            result.append(digit)
        }
        return result
    }
}

// MARK: - Thank You Overlay

private struct ThankYouOverlay: View {
    let fontSize: Double
    let onDismiss: () -> Void
    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.4).ignoresSafeArea()

            VStack(spacing: 20) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.green)
                    .scaleEffect(appeared ? 1 : 0.5)
                    .animation(.spring(), value: appeared)

                Text("Thank You!")
                    .font(.system(size: fontSize + 6, weight: .bold))

                Text("Your information has been submitted successfully.")
                    .font(.system(size: fontSize))
                    .multilineTextAlignment(.center)

                Button("Go to Home", action: onDismiss)
                    .font(.system(size: fontSize, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(10)
            }
            .padding()
            .background(Color(.systemBackground))
            .cornerRadius(16)
            .padding()
        }
        .transition(.opacity)
        .onAppear { appeared = true }
    }
}

// MARK: - Network

/// Posts the form through the worker (which validates, rate-limits and forwards it)
/// and returns whether it was accepted.
private func submitForm(_ form: NewcomerFormData) async -> Bool {
    // "Select..." is only the menu's placeholder, not an answer.
    func answer(_ value: String) -> String { value == "Select..." ? "" : value }

    let familyData = form.familyMembers
        .filter { !$0.name.isEmpty }
        .map { ["name": $0.name, "age": $0.age, "role": answer($0.role), "email": $0.email, "phone": $0.phone] }

    let payload: [String: Any] = [
        "name": form.name,
        "address": form.address,
        "phone": form.phone,
        "email": form.email,
        "gender": answer(form.gender),
        "family": familyData
    ]

    guard let (_, response) = try? await WorkerClient.post(["service": "newcomer", "form": payload]),
          let status = (response as? HTTPURLResponse)?.statusCode else { return false }
    return (200..<300).contains(status)
}

// MARK: - Helpers

private extension View {
    func formRowBackground() -> some View {
        self.listRowBackground(Color(.secondarySystemGroupedBackground))
    }
}

private func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}
