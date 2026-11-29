import SwiftUI
import ContactsUI

/// Pick 33: Apple's contact picker. Only the one person you choose is handed over; the app never reads the address book.
struct ContactPickerView: UIViewControllerRepresentable {
    let picked: (_ name: String, _ phone: String) -> Void

    func makeUIViewController(context: Context) -> CNContactPickerViewController {
        let p = CNContactPickerViewController()
        p.delegate = context.coordinator
        return p
    }
    func updateUIViewController(_ vc: CNContactPickerViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(picked: picked) }

    final class Coordinator: NSObject, CNContactPickerDelegate {
        let picked: (String, String) -> Void
        init(picked: @escaping (String, String) -> Void) { self.picked = picked }
        func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
            let name = CNContactFormatter.string(from: contact, style: .fullName) ?? ""
            let numbers = contact.phoneNumbers
            let best = numbers.first { $0.label == CNLabelPhoneNumberMobile || $0.label == CNLabelPhoneNumberiPhone } ?? numbers.first
            picked(name, best?.value.stringValue ?? "")
        }
    }
}

/// "From Contacts" under a person's two fields in Settings: fills the name and the number.
struct ContactFillButton: View {
    let nameKey: String
    let phoneKey: String
    @EnvironmentObject var store: Store
    @State private var picking = false
    var body: some View {
        Button { picking = true } label: { Label("From Contacts", systemImage: "person.crop.circle.badge.plus") }
            .frame(minHeight: 44)
            .accessibilityIdentifier("set-contacts-\(nameKey)")
            .sheet(isPresented: $picking) {
                ContactPickerView { name, phone in
                    if !name.isEmpty { store.set(nameKey, name) }
                    if !phone.isEmpty { store.set(phoneKey, phone) }
                    picking = false
                }.ignoresSafeArea()
            }
    }
}
