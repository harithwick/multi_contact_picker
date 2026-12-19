import Contacts
import ContactsUI
import Flutter
import SwiftUI
import UIKit

/// Reads the device address book for the multi contact picker. Read-only.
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

  private static func readAll(from store: CNContactStore) throws -> [ContactMessage] {
    let keys: [CNKeyDescriptor] = [
      CNContactIdentifierKey as CNKeyDescriptor,
      CNContactGivenNameKey as CNKeyDescriptor,
      CNContactFamilyNameKey as CNKeyDescriptor,
      CNContactOrganizationNameKey as CNKeyDescriptor,
      CNContactPhoneNumbersKey as CNKeyDescriptor,
      CNContactEmailAddressesKey as CNKeyDescriptor,
      CNContactImageDataAvailableKey as CNKeyDescriptor,
      CNContactFormatter.descriptorForRequiredKeys(for: .fullName),
    ]
    let request = CNContactFetchRequest(keysToFetch: keys)
    request.unifyResults = true
    var result: [ContactMessage] = []
    try store.enumerateContacts(with: request) { contact, _ in
      let name = CNContactFormatter.string(from: contact, style: .fullName)
      let displayName = (name?.isEmpty == false ? name : nil) ?? contact.organizationName
      result.append(
        ContactMessage(
          id: contact.identifier,
          displayName: displayName,
          givenName: contact.givenName.isEmpty ? nil : contact.givenName,
          familyName: contact.familyName.isEmpty ? nil : contact.familyName,
          organization: contact.organizationName.isEmpty ? nil : contact.organizationName,
          phones: contact.phoneNumbers.map {
            LabeledValueMessage(value: $0.value.stringValue, label: label($0.label))
          },
          emails: contact.emailAddresses.map {
            LabeledValueMessage(value: $0.value as String, label: label($0.label))
          },
          hasThumbnail: contact.imageDataAvailable
        ))
    }
    return result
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
