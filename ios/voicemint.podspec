Pod::Spec.new do |s|
  s.name             = 'voicemint'
  s.version          = '0.1.1'
  s.summary          = 'Flutter plugin: talk to a VoiceMint agent by voice.'
  s.homepage         = 'https://github.com/alphaaiservice/voicemint-flutter'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = { 'Alpha AI Service Pvt Ltd' => 'https://github.com/alphaaiservice' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.platform         = :ios, '15.0'
  s.swift_version    = '5.9'
  s.dependency 'Flutter'
  # The native SDK (https://github.com/alphaaiservice/voicemint-ios). Until it is
  # on CocoaPods trunk, add to your app's ios/Podfile:
  #   pod 'VoiceMintCore', :git => 'https://github.com/alphaaiservice/voicemint-ios.git', :tag => '0.1.0'
  #   pod 'VoiceMint',     :git => 'https://github.com/alphaaiservice/voicemint-ios.git', :tag => '0.1.0'
  s.dependency 'VoiceMint', '~> 0.1.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
end
