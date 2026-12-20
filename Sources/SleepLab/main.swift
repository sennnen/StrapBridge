import Foundation
import StrapCore

// Fits the sleep stage model to PhysioNet "sleep-accel" (Walch et al. 2019, ODC-By 1.0) and measures it on
// people left out of each fit.  Usage: SleepLab <folder of text files> [model file to write]

struct Night: Sendable {
  let name: String
  let start: UInt32
  let end: UInt32
  let readings: [Reading]
  let rows: [[Double]?]
  let stages: [SleepStage?]
}

func table(_ path: String) throws -> [[Double]] {
  try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n").map { line in
    line.split { $0 == " " || $0 == "," }.compactMap { Double($0) }
  }
}

func load(_ folder: String, _ name: String) throws -> Night? {
  // Times count from the start of the lab recording; an offset keeps them positive.
  let base: UInt32 = 1_000_000_020
  let labels = try table("\(folder)/\(name)_labeled_sleep.txt").filter { $0.count == 2 }
  guard let last = labels.last?[0] else { return nil }
  let end = base + UInt32(last) + SleepStager.epoch
  var seconds: [UInt32: Reading] = [:]
  for row in try table("\(folder)/\(name)_acceleration.txt") where row.count == 4 && row[0] >= 0 {
    let unix = base + UInt32(row[0])
    let down = SIMD3(Float(row[1]), Float(row[2]), Float(row[3]))
    let length = (down * down).sum().squareRoot()
    seconds[unix] = Reading(unix: unix, gravity: length > 0.5 ? down / length : nil)
  }
  for row in try table("\(folder)/\(name)_heartrate.txt") where row.count == 2 && row[0] >= 0 {
    let unix = base + UInt32(row[0])
    seconds[unix, default: Reading(unix: unix)].heartRate = UInt8(min(240, max(25, row[1])))
  }
  let readings = seconds.values.filter { $0.unix < end }.sorted { $0.unix < $1.unix }
  let rows = SleepStager.features(start: base, end: end, readings: readings)
  var stages = [SleepStage?](repeating: nil, count: rows.count)
  for label in labels where label[0] >= 0 {
    let at = Int(label[0]) / Int(SleepStager.epoch)
    guard at < stages.count else { continue }
    stages[at] =
      switch Int(label[1]) {
      case 0: .awake
      case 1, 2: .light
      case 3, 4: .deep
      case 5: .rem
      default: nil
      }
  }
  return Night(name: name, start: base, end: end, readings: readings, rows: rows, stages: stages)
}

func fit(_ nights: [Night]) -> SleepStager.Model {
  let count = SleepStage.allCases.count
  let examples = nights.flatMap { night in
    zip(night.rows, night.stages).compactMap { row, stage in row.flatMap { r in stage.map { (r, $0) } } }
  }
  var prior = [Double](repeating: 1, count: count)
  for (_, stage) in examples { prior[stage.rawValue] += 1 }
  let total = prior.reduce(0, +)
  prior = prior.map { $0 / total }
  var transitions = [[Double]](repeating: [Double](repeating: 1, count: count), count: count)
  for night in nights {
    for (before, after) in zip(night.stages, night.stages.dropFirst()) {
      if let before, let after { transitions[before.rawValue][after.rawValue] += 1 }
    }
  }
  transitions = transitions.map { row in row.map { $0 / row.reduce(0, +) } }
  return train(examples, prior: prior, transitions: transitions)
}

/// A fixed sequence, so the same data always gives the same model.
struct Dice {
  var state: UInt64 = 42
  mutating func roll() -> UInt64 {
    state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
    return state >> 33
  }
  mutating func small() -> Double { (Double(roll()) / Double(1 << 31) - 0.5) * 0.4 }
}

/// Stochastic gradient descent on cross-entropy, in batches of 64, with a light ridge penalty.
func train(
  _ ordered: [([Double], SleepStage)], prior: [Double], transitions: [[Double]]
) -> SleepStager.Model {
  let units = 8
  let ridge = 0.0005
  var dice = Dice()
  var model = SleepStager.Model(
    hidden: (0..<units).map { _ in (0..<SleepStager.featureCount).map { _ in dice.small() } },
    output: SleepStage.allCases.map { _ in (0...units).map { _ in dice.small() } },
    prior: prior, transitions: transitions)
  var examples = ordered
  for at in examples.indices.reversed() where at > 0 {
    examples.swapAt(at, Int(dice.roll() % UInt64(at + 1)))
  }
  var step = 0.05
  for _ in 0..<25 {
    for from in stride(from: 0, to: examples.count, by: 64) {
      let batch = examples[from..<min(from + 64, examples.count)]
      var hiddenSlope = model.hidden.map { $0.map { $0 * ridge } }
      var outputSlope = model.output.map { $0.map { $0 * ridge } }
      for (row, stage) in batch {
        let (hidden, stages) = model.evaluate(row)
        var back = [Double](repeating: 0, count: units)
        for k in stages.indices {
          let error = (stages[k] - (k == stage.rawValue ? 1 : 0)) / Double(batch.count)
          for j in hidden.indices { outputSlope[k][j] += error * hidden[j] }
          for j in 0..<units { back[j] += error * model.output[k][j] }
        }
        for j in 0..<units {
          let error = back[j] * (1 - hidden[j] * hidden[j])
          for f in row.indices { hiddenSlope[j][f] += error * row[f] }
        }
      }
      for j in model.hidden.indices {
        for f in model.hidden[j].indices { model.hidden[j][f] -= step * hiddenSlope[j][f] }
      }
      for k in model.output.indices {
        for j in model.output[k].indices { model.output[k][j] -= step * outputSlope[k][j] }
      }
    }
    step *= 0.88
  }
  return model
}

/// For every night, a model that never saw that person.
func leaveOneOut(_ nights: [Night]) async -> [SleepStager.Model] {
  await withTaskGroup(of: (Int, SleepStager.Model).self) { group in
    for held in nights.indices {
      group.addTask { (held, fit(nights.indices.filter { $0 != held }.map { nights[$0] })) }
    }
    var models: [Int: SleepStager.Model] = [:]
    for await (held, model) in group { models[held] = model }
    return nights.indices.compactMap { models[$0] }
  }
}

func kappa(_ table: [[Double]]) -> Double {
  let total = table.joined().reduce(0, +)
  let agreed = table.indices.reduce(0) { $0 + table[$1][$1] } / total
  let chance = table.indices.reduce(0) { sum, k in
    sum + table[k].reduce(0, +) / total * table.reduce(0) { $0 + $1[k] } / total
  }
  return (agreed - chance) / (1 - chance)
}

let arguments = CommandLine.arguments
guard arguments.count >= 2 else { fatalError("usage: SleepLab <folder> [model file]") }
let names = try FileManager.default.contentsOfDirectory(atPath: arguments[1])
  .filter { $0.hasSuffix("_labeled_sleep.txt") }.map { $0.replacing("_labeled_sleep.txt", with: "") }
  .sorted()
let nights = try names.compactMap { try load(arguments[1], $0) }
print("nights \(nights.count), epochs \(nights.reduce(0) { $0 + $1.rows.count })")

let models = await leaveOneOut(nights)
let folds = nights.indices.map { SleepStager.decode(nights[$0].rows, with: models[$0]) }
var confusion = Array(repeating: Array(repeating: 0.0, count: 4), count: 4)
var each: [Double] = []
var minutes: [[Double]] = [[], [], [], []]
var skipped = 0
for (at, night) in nights.enumerated() {
  var own = Array(repeating: Array(repeating: 0.0, count: 4), count: 4)
  for (truth, guess) in zip(night.stages, folds[at]) {
    guard let truth else { continue }
    guard let guess else { skipped += 1; continue }
    own[truth.rawValue][guess.rawValue] += 1
  }
  for t in 0..<4 { for g in 0..<4 { confusion[t][g] += own[t][g] } }
  if night.rows.contains(where: { $0 != nil }) { each.append(kappa(own)) }
  for k in 0..<4 { minutes[k].append((own.reduce(0) { $0 + $1[k] } - own[k].reduce(0, +)) / 2) }
}
func percent(_ value: Double) -> String { String(format: "%.1f%%", 100 * value) }
let total = confusion.joined().reduce(0, +)
print("held-out epochs \(Int(total)), skipped for missing heart rate \(skipped)")
print("rows: lab  columns: ours  (awake light deep rem)")
for row in confusion { print(row.map { String(format: "%6.0f", $0) }.joined()) }
print("four stages: accuracy \(percent((0..<4).reduce(0) { $0 + confusion[$1][$1] } / total)), kappa \(String(format: "%.3f", kappa(confusion)))")
print("  always 'light' would score \(percent(confusion[1].reduce(0, +) / total))")
for stage in SleepStage.allCases {
  let k = stage.rawValue
  let bias = minutes[k].reduce(0, +) / Double(nights.count)
  let spread = minutes[k].map { abs($0) }.reduce(0, +) / Double(nights.count)
  print("  \(stage): found \(percent(confusion[k][k] / confusion[k].reduce(0, +))), right when claimed \(percent(confusion[k][k] / max(1, confusion.reduce(0) { $0 + $1[k] }))), nightly minutes off by \(String(format: "%.0f (bias %+.0f)", spread, bias))")
}
let asleep = confusion[1...].reduce(0) { $0 + $1.reduce(0, +) }
let asleepFound = confusion[1...].reduce(0) { $0 + $1[1...].reduce(0, +) }
print("sleep found \(percent(asleepFound / asleep)), wake found \(percent(confusion[0][0] / confusion[0].reduce(0, +)))")
print("per-person kappa \(each.sorted().map { String(format: "%.2f", $0) }.joined(separator: " "))")
let found = nights.map { SleepFinder.sessions(in: $0.readings) }
print("nights where a sleep period was found: \(found.filter { !$0.isEmpty }.count) of \(nights.count); share of lab sleep inside it, worst night \(percent(zip(nights, found).map { night, sessions in let slept = night.stages.indices.filter { night.stages[$0] != nil && night.stages[$0] != .awake }; return Double(slept.filter { at in let t = night.start + UInt32(at) * 30; return sessions.contains { $0.start <= t && t < $0.end } }.count) / Double(slept.count) }.min() ?? 0))")

for (night, sessions) in zip(nights, found) where sessions.isEmpty {
  let turns = night.readings.count
  print("  not found: \(night.name), \(turns) seconds of movement, \(night.readings.filter { $0.heartRate != nil }.count) heart rates")
}

if arguments.count > 2 {
  let model = fit(nights)
  func text(_ row: [Double]) -> String {
    "[" + row.map { String(format: "%.5f", $0) }.joined(separator: ", ") + "]"
  }
  let source = """
    // Written by `swift run -c release SleepLab <folder>`. Do not edit by hand.
    extension SleepStager.Model {
      static let trained = SleepStager.Model(
        hidden: [
          \(model.hidden.map(text).joined(separator: ",\n      ")),
        ],
        output: [
          \(model.output.map(text).joined(separator: ",\n      ")),
        ],
        prior: \(text(model.prior)),
        transitions: [
          \(model.transitions.map(text).joined(separator: ",\n      ")),
        ])
    }

    """
  try source.write(toFile: arguments[2], atomically: true, encoding: .utf8)
  print("wrote \(arguments[2])")
}
