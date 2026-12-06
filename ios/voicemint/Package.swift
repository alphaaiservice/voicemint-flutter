// swift-tools-version: 5.9
// The Swift Package Manager side of the iOS plugin, in the layout Flutter
// expects (ios/<plugin>/Package.swift, sources in Sources/<plugin>). Apps that
// have not enabled Swift Package Manager use ../voicemint.podspec instead,
// which builds the same sources.

import PackageDescription

// The native SDK, https://github.com/alphaaiservice/voicemint-ios (not on
// CocoaPods trunk, which has been read-only since 2 December 2026). Keep the
// version in step with voicemint_ios_version in ../voicemint.podspec and
// voicemintAndroidVersion in ../../android/build.gradle; release.yml checks
// that all of them are published.
let voicemintIOSURL = "https://github.com/alphaaiservice/voicemint-ios.git"
let voicemintIOSVersion: Version = "0.1.1"

let package = Package(
    name: "voicemint",
    platforms: [
        .iOS("15.0"),
    ],
    products: [
        .library(name: "voicemint", targets: ["voicemint"]),
    ],
    dependencies: [
        .package(url: voicemintIOSURL, .upToNextMinor(from: voicemintIOSVersion)),
    ],
    targets: [
        .target(
            name: "voicemint",
            dependencies: [
                .product(name: "VoiceMint", package: "voicemint-ios"),
            ]
        ),
    ]
)
