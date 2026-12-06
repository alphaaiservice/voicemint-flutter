Pod::Spec.new do |s|
  s.name             = 'voicemint'
  s.version          = '0.1.1'
  s.summary          = 'Flutter plugin: talk to a VoiceMint agent by voice.'
  s.homepage         = 'https://github.com/alphaaiservice/voicemint-flutter'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = { 'Alpha AI Service Pvt Ltd' => 'developers@alphaaiservice.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.platform         = :ios, '15.0'
  s.swift_version    = '5.9'
  s.dependency 'Flutter'
  # The native SDK (https://github.com/alphaaiservice/voicemint-ios), pinned to a
  # version released on CocoaPods trunk. Keep it in step with
  # voicemintAndroidVersion in android/build.gradle; release.yml fails if either
  # is not published. To test an unreleased SDK, add to your app's ios/Podfile:
  #   pod 'VoiceMintCore', :git => 'https://github.com/alphaaiservice/voicemint-ios.git', :tag => 'v0.1.1'
  #   pod 'VoiceMint',     :git => 'https://github.com/alphaaiservice/voicemint-ios.git', :tag => 'v0.1.1'
  s.dependency 'VoiceMint', '~> 0.1.1'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
end
