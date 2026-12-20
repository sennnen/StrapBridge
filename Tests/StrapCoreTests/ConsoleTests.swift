import Testing

@testable import StrapCore

@Suite struct ConsoleReaderTests {
  /// Split as the strap split it on 20 December: the figure runs over into the next packet.
  @Test func joinsAFigureSplitAcrossPackets() {
    var reader = ConsoleReader()
    #expect(reader.push("detected  24, 9222769: SUPERVISOR: SOC report: 86.") == [])
    #expect(reader.push("80  24, 9233190: BLE_CMD: Command Get Data Range  ") == [86.8])
  }

  @Test func findsEachReportOnce() {
    var reader = ConsoleReader()
    #expect(reader.push("SOC report: 87.90  x SOC report: 87.60 ") == [87.9, 87.6])
    #expect(reader.push(" more text") == [])
  }

  @Test func waitsWhileTheLabelItselfIsSplit() {
    var reader = ConsoleReader()
    #expect(reader.push("SUPERVISOR: SOC rep") == [])
    #expect(reader.push("ort: 9") == [])
    #expect(reader.push("1.2 ") == [91.2])
  }

  @Test func ignoresAnImpossibleCharge() {
    var reader = ConsoleReader()
    #expect(reader.push("SOC report: 870.1 ") == [])
  }
}
