// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "StrapBridge",
  platforms: [.iOS(.v18), .macOS(.v15)],
  products: [.library(name: "StrapLink", targets: ["StrapLink", "StrapCore", "ObjCGuard"])],
  targets: [
    .target(name: "StrapCore"),
    .target(name: "StrapLink", dependencies: ["StrapCore"]),
    .target(name: "ObjCGuard"),
    .executableTarget(name: "StrapRecorder", dependencies: ["StrapLink"]),
    .executableTarget(name: "SleepLab", dependencies: ["StrapCore"]),
    .testTarget(
      name: "StrapCoreTests", dependencies: ["StrapCore"], resources: [.copy("Captures")]),
  ]
)
