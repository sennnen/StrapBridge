import Foundation
import StrapCore
import StrapLink

// Syncs a strap into a database on this Mac, with the same code the phone uses.
// Usage: StrapRecorder <database> <log> <seconds> [quiet]
// "quiet" leaves live heart rate off, as the phone does in the background.
let arguments = CommandLine.arguments
guard arguments.count >= 4, let seconds = Double(arguments[3]) else {
  FileHandle.standardError.write(Data("usage: StrapRecorder <database> <log> <seconds> [quiet]\n".utf8))
  exit(2)
}
FileManager.default.createFile(atPath: arguments[2], contents: nil)
guard let output = FileHandle(forWritingAtPath: arguments[2]) else { exit(2) }
let begun = Date()
@MainActor func log(_ text: String) {
  output.write(Data(String(format: "%8.1f %@\n", Date().timeIntervalSince(begun), text).utf8))
}
do {
  let link = StrapLink(store: try Store(path: arguments[1]))
  var rates: [UInt8] = []
  link.onStatus = { log("status \($0)") }
  link.onNote = { log("note \($0)") }
  link.onSyncFinished = { log("sync \($0), \($1) new records; live \(rates.suffix(5))") }
  link.onHeartRate = { if let rate = $0 { rates.append(rate) } }
  link.setLive(!arguments.dropFirst(4).contains("quiet"))
  link.start()
  DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
    link.stop()
    log("live readings \(rates.count), range \(rates.min() ?? 0)-\(rates.max() ?? 0)")
    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { log("DONE"); exit(0) }
  }
  RunLoop.main.run()
} catch {
  log("DONE failed: \(error)")
  exit(1)
}
