require "json"

package = JSON.parse(File.read(File.join(__dir__, "package.json")))

# Embeds OpenSSL.framework (needed by HaishinKit's SRT module) in the app. See the file.
require_relative 'ios/live_spm_embed'

Pod::Spec.new do |s|
  s.name         = "NitroMediaLiveStream"
  s.version      = package["version"]
  s.summary      = package["description"]
  s.homepage     = package["homepage"]
  s.license      = package["license"]
  s.authors      = package["author"]

  # HaishinKit 2.x needs iOS 15.
  s.platforms    = { :ios => min_ios_version_supported }
  s.source       = { :git => "https://github.com/Gautham495/react-native-nitro-media-live-stream.git", :tag => "#{s.version}" }

  s.source_files = [
    "ios/**/*.{swift}",
    "ios/**/*.{m,mm}",
    "cpp/**/*.{hpp,cpp}",
  ]

  s.frameworks = ["AVFoundation", "CoreMedia", "VideoToolbox"]

  load 'nitrogen/generated/ios/NitroMediaLiveStream+autolinking.rb'
  add_nitrogen_files(s)

  s.dependency 'React-jsi'
  s.dependency 'React-callinvoker'
  # For HybridCameraOutputSpec.
  s.dependency 'VisionCamera'
  # For AnvilCaptureSource and AnvilSampleConsumer: the shared capture core.
  s.dependency 'NitroVisionCameraAnvil'

  # HaishinKit 2.x is distributed only as a Swift package (it has no podspec).
  # `spm_dependency` is React Native's helper for that (React Native 0.75 and later).
  # It requires the app's Podfile to use `use_frameworks! :linkage => :dynamic`.
  spm_dependency(s,
    url: 'https://github.com/HaishinKit/HaishinKit.swift.git',
    requirement: { kind: 'exactVersion', version: '2.3.3' },
    products: ['HaishinKit', 'RTMPHaishinKit', 'SRTHaishinKit']
  )

  install_modules_dependencies(s)
end
