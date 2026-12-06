Pod::Spec.new do |s|
  s.name             = 'voicemint'
  s.version          = '0.1.1'
  s.summary          = 'Flutter plugin: talk to a VoiceMint agent by voice.'
  s.homepage         = 'https://github.com/alphaaiservice/voicemint-flutter'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = { 'Alpha AI Service Pvt Ltd' => 'developers@alphaaiservice.com' }
  s.source           = { :path => '.' }
  # Shared with Swift Package Manager (voicemint/Package.swift).
  s.source_files     = 'voicemint/Sources/voicemint/**/*.swift'
  s.platform         = :ios, '15.0'
  s.swift_version    = '5.9'
  s.dependency 'Flutter'
  # The native SDK, https://github.com/alphaaiservice/voicemint-ios. With Swift
  # Package Manager enabled, Flutter uses voicemint/Package.swift instead of
  # this podspec. With CocoaPods, VoiceMint is not on trunk (read-only since
  # 2 December 2026), so the app's ios/Podfile must take it from the git tag
  # (see README "iOS"):
  #   pod 'VoiceMintCore', :git => 'https://github.com/alphaaiservice/voicemint-ios.git', :tag => 'v0.1.1'
  #   pod 'VoiceMint',     :git => 'https://github.com/alphaaiservice/voicemint-ios.git', :tag => 'v0.1.1'
  # Keep voicemint_ios_version in step with voicemint/Package.swift and
  # voicemintAndroidVersion in android/build.gradle; release.yml checks that
  # all of them are published.
  voicemint_ios_version = '0.1.1'
  s.dependency 'VoiceMint', "~> #{voicemint_ios_version}"
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
end
