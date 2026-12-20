#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint multi_contact_picker.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'multi_contact_picker'
  s.version          = '2.2.0'
  s.summary          = 'Read-only address book access for the multi_contact_picker Flutter package.'
  s.description      = <<-DESC
Reads contacts with the Contacts framework, including iOS 18 limited access.
                       DESC
  s.homepage         = 'https://github.com/agent44-ai/multi_contact_picker'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'harithwick' => 'https://github.com/harithwick' }
  s.source           = { :path => '.' }
  s.source_files = 'multi_contact_picker/Sources/multi_contact_picker/**/*.swift'
  s.frameworks = 'Contacts', 'ContactsUI', 'SwiftUI'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'

  # If your plugin requires a privacy manifest, for example if it uses any
  # required reason APIs, update the PrivacyInfo.xcprivacy file to describe your
  # plugin's privacy impact, and then uncomment this line. For more information,
  # see https://developer.apple.com/documentation/bundleresources/privacy_manifest_files
  # s.resource_bundles = {'multi_contact_picker_privacy' => ['multi_contact_picker/Sources/multi_contact_picker/PrivacyInfo.xcprivacy']}
end
