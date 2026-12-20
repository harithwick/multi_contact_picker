import Contacts
import ContactsUI
import Flutter
import SwiftUI
import UIKit

/// Reads the device address book for the multi contact picker. New contacts
/// are saved by the system's own new-contact screen.
public class MultiContactPickerPlugin: NSObject, FlutterPlugin, ContactsHostApi {
  private let store = CNContactStore()

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = MultiContactPickerPlugin()
    ContactsHostApiSetup.setUp(binaryMessenger: registrar.messenger(), api: instance)
  }

  // MARK: Permissions

  func checkPermission() throws -> PermissionStatusMessage {
    return Self.map(CNContactStore.authorizationStatus(for: .contacts))
  }

  func requestPermission() async throws -> PermissionStatusMessage {
    let current = CNContactStore.authorizationStatus(for: .contacts)
    guard current == .notDetermined else { return Self.map(current) }
    do {
      _ = try await store.requestAccess(for: .contacts)
    } catch {
      // A refusal also arrives as an error. The status below says what happened.
    }
    return Self.map(CNContactStore.authorizationStatus(for: .contacts))
  }

  private static func map(_ status: CNAuthorizationStatus) -> PermissionStatusMessage {
    if #available(iOS 18.0, *), status == .limited {
      return .limited
    }
    switch status {
    case .authorized: return .granted
    case .notDetermined: return .denied
    // iOS never shows the prompt a second time, so a refusal is final until
    // the user changes it in Settings.
    case .denied: return .permanentlyDenied
    case .restricted: return .restricted
    @unknown default: return .denied
    }
  }

  func openSettings() throws -> Bool {
    guard let url = URL(string: UIApplication.openSettingsURLString),
      UIApplication.shared.canOpenURL(url)
    else { return false }
    UIApplication.shared.open(url)
    return true
  }

  // MARK: Contacts

  func getContacts() async throws -> [ContactMessage] {
    let status = try checkPermission()
    guard status == .granted || status == .limited else {
      throw PigeonError(code: "permission_denied", message: "Contacts access has not been granted.", details: nil)
    }
    let store = self.store
    return try await Task.detached(priority: .userInitiated) {
      try Self.readAll(from: store)
    }.value
  }

  /// The keys the list reads for every contact.
  fileprivate static let listKeys: [CNKeyDescriptor] = [
    CNContactIdentifierKey as CNKeyDescriptor,
    CNContactGivenNameKey as CNKeyDescriptor,
    CNContactFamilyNameKey as CNKeyDescriptor,
    CNContactPhoneticGivenNameKey as CNKeyDescriptor,
    CNContactPhoneticFamilyNameKey as CNKeyDescriptor,
    CNContactOrganizationNameKey as CNKeyDescriptor,
    CNContactPhoneticOrganizationNameKey as CNKeyDescriptor,
    CNContactPhoneNumbersKey as CNKeyDescriptor,
    CNContactEmailAddressesKey as CNKeyDescriptor,
    CNContactImageDataAvailableKey as CNKeyDescriptor,
    CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
    CNContactFormatter.descriptorForRequiredKeys(for: .phoneticFullName),
  ]

  private static func readAll(from store: CNContactStore) throws -> [ContactMessage] {
    let request = CNContactFetchRequest(keysToFetch: listKeys)
    request.unifyResults = true
    // The order the user chose in Settings > Contacts, in their language.
    request.sortOrder = .userDefault
    let collation = UILocalizedIndexedCollation.current()
    let titles = collation.sectionTitles
    // The letter comes from the same name the list is sorted by, so that a
    // surname-first sort files "Mia Email" under E, as the Contacts app does.
    let familyFirst = CNContactsUserDefaults.shared().sortOrder == .familyName
    var result: [ContactMessage] = []
    var row = 0
    try store.enumerateContacts(with: request) { contact, _ in
      var item = Self.message(for: contact)
      // Japanese and Chinese names index by their reading when the contact
      // has one, the way the Contacts app does.
      let key = SortName(Self.sortName(of: contact, familyFirst: familyFirst) ?? item.displayName)
      let section = collation.section(for: key, collationStringSelector: #selector(getter: SortName.name))
      if section >= 0 && section < titles.count {
        item.sectionLabel = titles[section]
        item.sortKey = String(format: "%04d%07d", section, row)
      }
      row += 1
      result.append(item)
    }
    return result
  }

  /// The name the Contacts app sorts and indexes by: the reading when there
  /// is one, in the user's sort order. Nil when the contact has no name.
  private static func sortName(of contact: CNContact, familyFirst: Bool) -> String? {
    func part(_ phoneticKey: String, _ phonetic: String, _ plain: String) -> String {
      let reading = contact.isKeyAvailable(phoneticKey) ? phonetic : ""
      return reading.isEmpty ? plain : reading
    }
    let given = part(CNContactPhoneticGivenNameKey, contact.phoneticGivenName, contact.givenName)
    let family = part(CNContactPhoneticFamilyNameKey, contact.phoneticFamilyName, contact.familyName)
    let parts = (familyFirst ? [family, given] : [given, family])
      .map { $0.trimmingCharacters(in: .whitespaces) }
      .filter { !$0.isEmpty }
    return parts.isEmpty ? nil : parts.joined(separator: " ")
  }

  /// Builds a message from whatever keys the contact carries. Contacts from
  /// the system picker may lack some, and reading a missing key would crash.
  private static func message(
    for contact: CNContact,
    phones: [CNLabeledValue<CNPhoneNumber>]? = nil,
    emails: [CNLabeledValue<NSString>]? = nil
  ) -> ContactMessage {
    func has(_ key: String) -> Bool { contact.isKeyAvailable(key) }
    let given = has(CNContactGivenNameKey) ? contact.givenName : ""
    let family = has(CNContactFamilyNameKey) ? contact.familyName : ""
    let organization = has(CNContactOrganizationNameKey) ? contact.organizationName : ""
    let formatterKeys = CNContactFormatter.descriptorForRequiredKeys(for: .fullName)
    var name: String?
    if contact.areKeysAvailable([formatterKeys]) {
      name = CNContactFormatter.string(from: contact, style: .fullName)
    }
    if name?.isEmpty != false {
      name = [given, family].filter { !$0.isEmpty }.joined(separator: " ")
    }
    let displayName = (name?.isEmpty == false ? name! : organization)
    let phoneValues = phones ?? (has(CNContactPhoneNumbersKey) ? contact.phoneNumbers : [])
    let emailValues = emails ?? (has(CNContactEmailAddressesKey) ? contact.emailAddresses : [])
    return ContactMessage(
      id: contact.identifier,
      displayName: displayName,
      givenName: given.isEmpty ? nil : given,
      familyName: family.isEmpty ? nil : family,
      organization: organization.isEmpty ? nil : organization,
      phones: phoneValues.map {
        LabeledValueMessage(value: $0.value.stringValue, label: label($0.label))
      },
      emails: emailValues.map {
        LabeledValueMessage(value: $0.value as String, label: label($0.label))
      },
      hasThumbnail: has(CNContactImageDataAvailableKey) ? contact.imageDataAvailable : false
    )
  }

  private static func label(_ raw: String?) -> String? {
    guard let raw = raw, !raw.isEmpty else { return nil }
    return CNLabeledValue<NSString>.localizedString(forLabel: raw)
  }

  func getThumbnail(id: String) async throws -> FlutterStandardTypedData? {
    let store = self.store
    return await Task.detached(priority: .utility) { () -> FlutterStandardTypedData? in
      let keys = [CNContactThumbnailImageDataKey as CNKeyDescriptor]
      guard let contact = try? store.unifiedContact(withIdentifier: id, keysToFetch: keys),
        let data = contact.thumbnailImageData
      else { return nil }
      return FlutterStandardTypedData(bytes: data)
    }.value
  }

  // MARK: The phone's own picker (no permission needed)

  private var activePicker: SystemPickerDelegate?

  func systemPickerSupport() throws -> SystemPickerSupportMessage {
    // CNContactPickerViewController can return several contacts on every
    // iOS version this plugin supports.
    return .multiple
  }

  @MainActor
  func pickWithSystemPicker(field: SystemPickerFieldMessage, multiple: Bool, limit: Int64) async throws
    -> [ContactMessage]?
  {
    guard let presenter = Self.topViewController() else {
      throw PigeonError(code: "no_view", message: "There is no screen to show the picker on.", details: nil)
    }
    guard activePicker == nil else {
      throw PigeonError(code: "already_active", message: "The contact picker is already open.", details: nil)
    }
    let picker = CNContactPickerViewController()
    switch field {
    case .phone:
      picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
      picker.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
      if !multiple {
        // With one number the contact is chosen straight away; with several
        // the user taps the number they want.
        picker.predicateForSelectionOfContact = NSPredicate(format: "phoneNumbers.@count == 1")
      }
    case .email:
      picker.displayedPropertyKeys = [CNContactEmailAddressesKey]
      picker.predicateForEnablingContact = NSPredicate(format: "emailAddresses.@count > 0")
      if !multiple {
        picker.predicateForSelectionOfContact = NSPredicate(format: "emailAddresses.@count == 1")
      }
    case .contact:
      picker.displayedPropertyKeys = [CNContactPhoneNumbersKey, CNContactEmailAddressesKey]
      if !multiple {
        picker.predicateForSelectionOfContact = NSPredicate(value: true)
      }
    }
    let cap = limit > 0 ? Int(limit) : Int.max
    let results: [ContactMessage]? = await withCheckedContinuation { continuation in
      let delegate: SystemPickerDelegate
      let finish: ([ContactMessage]?) -> Void = { [weak self] messages in
        self?.activePicker = nil
        continuation.resume(returning: messages.map { Array($0.prefix(cap)) })
      }
      if multiple {
        delegate = MultiplePickerDelegate(field: field, finish: finish)
      } else {
        delegate = SinglePickerDelegate(field: field, finish: finish)
      }
      activePicker = delegate
      picker.delegate = delegate
      presenter.present(picker, animated: true)
    }
    return results
  }

  /// Turns the picker's choices into messages. A chosen phone or email keeps
  /// only that value; a chosen contact keeps the values the field asks for.
  fileprivate static func messages(
    field: SystemPickerFieldMessage,
    contacts: [CNContact],
    properties: [CNContactProperty]
  ) -> [ContactMessage] {
    var order: [String] = []
    var byId: [String: (CNContact, [CNLabeledValue<CNPhoneNumber>], [CNLabeledValue<NSString>])] = [:]
    for contact in contacts where byId[contact.identifier] == nil {
      order.append(contact.identifier)
      let phones = contact.isKeyAvailable(CNContactPhoneNumbersKey) ? contact.phoneNumbers : []
      let emails = contact.isKeyAvailable(CNContactEmailAddressesKey) ? contact.emailAddresses : []
      byId[contact.identifier] = (
        contact, field == .email ? [] : phones, field == .phone ? [] : emails
      )
    }
    for property in properties {
      let contact = property.contact
      if byId[contact.identifier] == nil {
        order.append(contact.identifier)
        byId[contact.identifier] = (contact, [], [])
      }
      let id = property.identifier
      if let number = property.value as? CNPhoneNumber {
        let labeled =
          (contact.isKeyAvailable(CNContactPhoneNumbersKey)
            ? contact.phoneNumbers.first { $0.identifier == id } : nil)
          ?? CNLabeledValue(label: property.label, value: number)
        byId[contact.identifier]!.1.append(labeled)
      } else if let email = property.value as? NSString {
        let labeled =
          (contact.isKeyAvailable(CNContactEmailAddressesKey)
            ? contact.emailAddresses.first { $0.identifier == id } : nil)
          ?? CNLabeledValue(label: property.label, value: email)
        byId[contact.identifier]!.2.append(labeled)
      }
    }
    return order.compactMap { id in
      guard let entry = byId[id] else { return nil }
      var result = Self.message(for: entry.0, phones: entry.1, emails: entry.2)
      // Without permission the app can't load photos later.
      result.hasThumbnail = false
      return result
    }
  }

  func deviceRegion() throws -> String? {
    if #available(iOS 16, *) {
      return Locale.current.region?.identifier.uppercased()
    }
    return Locale.current.regionCode?.uppercased()
  }

  // MARK: New contact

  private var activeNewContact: NewContactDelegate?

  func canCreateContact() throws -> Bool {
    // The new-contact screen saves through this app's own access, so it is
    // offered only when the app can read contacts.
    let status = try checkPermission()
    return status == .granted || status == .limited
  }

  @MainActor
  func createContact(prefill: NewContactMessage) async throws -> ContactMessage? {
    guard let presenter = Self.topViewController() else {
      throw PigeonError(code: "no_view", message: "There is no screen to show the form on.", details: nil)
    }
    guard activeNewContact == nil else {
      throw PigeonError(code: "already_active", message: "The new-contact screen is already open.", details: nil)
    }
    let draft = CNMutableContact()
    if let name = prefill.name?.trimmingCharacters(in: .whitespaces), !name.isEmpty {
      // Split "Ada Lovelace" the simple way; the user can fix it in the form.
      let parts = name.split(separator: " ", maxSplits: 1).map(String.init)
      draft.givenName = parts[0]
      if parts.count > 1 { draft.familyName = parts[1] }
    }
    if let phone = prefill.phone, !phone.isEmpty {
      draft.phoneNumbers = [
        CNLabeledValue(label: CNLabelPhoneNumberMobile, value: CNPhoneNumber(stringValue: phone))
      ]
    }
    if let email = prefill.email, !email.isEmpty {
      draft.emailAddresses = [CNLabeledValue(label: CNLabelHome, value: email as NSString)]
    }
    let store = self.store
    let saved: CNContact? = await withCheckedContinuation { continuation in
      let delegate = NewContactDelegate { [weak self] contact in
        self?.activeNewContact = nil
        continuation.resume(returning: contact)
      }
      activeNewContact = delegate
      let form = CNContactViewController(forNewContact: draft)
      form.contactStore = store
      form.delegate = delegate
      let nav = UINavigationController(rootViewController: form)
      // A swipe down would close the form without telling the delegate.
      nav.isModalInPresentation = true
      presenter.present(nav, animated: true)
    }
    guard let saved = saved else { return nil }
    // Read it back the way the list does, so every field is there.
    let fresh = try? store.unifiedContact(withIdentifier: saved.identifier, keysToFetch: Self.listKeys)
    return Self.message(for: fresh ?? saved)
  }

  // MARK: Limited access (iOS 18+)

  @MainActor
  func presentLimitedAccessPicker() async throws -> Bool {
    guard #available(iOS 18.0, *) else { return false }
    guard let presenter = Self.topViewController() else { return false }
    return await withCheckedContinuation { continuation in
      var finished = false
      var host: UIViewController?
      let finish = {
        guard !finished else { return }
        finished = true
        host?.dismiss(animated: false)
        continuation.resume(returning: true)
      }
      // Apple calls the picker's completion off the main thread, but UIKit
      // dismissal must happen on it.
      let finishOnMain = { DispatchQueue.main.async { finish() } }
      let controller = UIHostingController(rootView: LimitedAccessPickerHost(onDone: finishOnMain))
      controller.view.backgroundColor = .clear
      controller.modalPresentationStyle = .overFullScreen
      host = controller
      presenter.present(controller, animated: false)
    }
  }

  @MainActor
  private static func topViewController() -> UIViewController? {
    let window = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow }
    var top = window?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }
}

/// An invisible view that opens Apple's contact access picker as soon as it appears.
@available(iOS 18.0, *)
private struct LimitedAccessPickerHost: View {
  let onDone: () -> Void
  @State private var isPresented = false

  var body: some View {
    Color.clear
      .contactAccessPicker(isPresented: $isPresented) { _ in onDone() }
      .onAppear { isPresented = true }
      .onChange(of: isPresented) { _, presented in
        if !presented { onDone() }
      }
  }
}

/// Hands back the saved contact, or nil when the user cancels.
private final class NewContactDelegate: NSObject, CNContactViewControllerDelegate {
  private var finish: ((CNContact?) -> Void)?

  init(finish: @escaping (CNContact?) -> Void) {
    self.finish = finish
  }

  func contactViewController(_ viewController: CNContactViewController, didCompleteWith contact: CNContact?) {
    viewController.navigationController?.dismiss(animated: true)
    finish?(contact)
    finish = nil
  }
}

/// Lets the collation read a name through the Objective-C runtime.
private final class SortName: NSObject {
  @objc let name: String
  init(_ name: String) { self.name = name }
}

private class SystemPickerDelegate: NSObject, CNContactPickerDelegate {
  let field: SystemPickerFieldMessage
  private var finish: (([ContactMessage]?) -> Void)?

  init(field: SystemPickerFieldMessage, finish: @escaping ([ContactMessage]?) -> Void) {
    self.field = field
    self.finish = finish
  }

  func complete(_ messages: [ContactMessage]?) {
    finish?(messages)
    finish = nil
  }

  func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
    complete(nil)
  }
}

/// Implements only the single-choice callbacks, so the picker closes on the
/// first tap.
private final class SinglePickerDelegate: SystemPickerDelegate {
  func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
    complete(MultiContactPickerPlugin.messages(field: field, contacts: [contact], properties: []))
  }

  func contactPicker(_ picker: CNContactPickerViewController, didSelect contactProperty: CNContactProperty) {
    complete(MultiContactPickerPlugin.messages(field: field, contacts: [], properties: [contactProperty]))
  }
}

/// Implements the plural callback, which makes the picker show checkmarks
/// and a Done button. Each chosen contact comes back with all of its values
/// for the field.
private final class MultiplePickerDelegate: SystemPickerDelegate {
  func contactPicker(_ picker: CNContactPickerViewController, didSelect contacts: [CNContact]) {
    complete(MultiContactPickerPlugin.messages(field: field, contacts: contacts, properties: []))
  }
}
