import Foundation
import SQLite3

public struct StoreError: Error, CustomStringConvertible {
  public let description: String
}

/// What the strap said, kept as raw bytes. Every reading is derived from these, so a better decoder
/// can be run over old nights. Not thread-safe: use it from one isolation domain.
public final class Store {
  private var db: OpaquePointer?

  /// Records stamped earlier than this came from a strap that had lost its clock.
  public static let earliest: UInt32 = 1_600_000_000

  public init(path: String, patience milliseconds: Int32 = 5_000) throws {
    guard sqlite3_open(path, &db) == SQLITE_OK else { throw failure("open") }
    // Another connection may be writing; wait for it rather than fail.
    sqlite3_busy_timeout(db, milliseconds)
    // The strap forgets what we acknowledge, so a commit has to survive power loss.
    try execute("PRAGMA journal_mode = WAL; PRAGMA synchronous = FULL; PRAGMA fullfsync = ON;")
    try execute(
      """
      CREATE TABLE IF NOT EXISTS record (
        version INTEGER NOT NULL, idx INTEGER NOT NULL, unix INTEGER NOT NULL,
        payload BLOB NOT NULL, PRIMARY KEY (version, idx, unix)) WITHOUT ROWID;
      CREATE INDEX IF NOT EXISTS record_unix ON record (unix);
      CREATE TABLE IF NOT EXISTS other (payload BLOB PRIMARY KEY, received REAL NOT NULL) WITHOUT ROWID;
      CREATE TABLE IF NOT EXISTS live (unix INTEGER PRIMARY KEY, bpm INTEGER NOT NULL);
      """)
  }

  deinit { sqlite3_close_v2(db) }

  /// Returns false when this exact record was already held.
  @discardableResult
  public func save(_ record: HistoryRecord) throws -> Bool {
    try insert(
      "INSERT OR IGNORE INTO record VALUES (?, ?, ?, ?)",
      [
        .integer(Int64(record.version)), .integer(Int64(record.index)),
        .integer(Int64(record.unixSeconds)), .blob(record.payload),
      ])
  }

  @discardableResult
  public func saveOther(_ payload: [UInt8], received: Date) throws -> Bool {
    try insert(
      "INSERT OR IGNORE INTO other VALUES (?, ?)",
      [.blob(payload), .real(received.timeIntervalSince1970)])
  }

  @discardableResult
  public func saveLive(unixSeconds: UInt32, heartRate: UInt8) throws -> Bool {
    try insert(
      "INSERT OR IGNORE INTO live VALUES (?, ?)",
      [.integer(Int64(unixSeconds)), .integer(Int64(heartRate))])
  }

  /// Make everything saved so far durable. History may be acknowledged only after this returns.
  public func commit() throws {
    if inTransaction { try execute("COMMIT") }
  }

  /// The first and last recorded seconds. A strap whose clock was lost stamps records years out; those stay
  /// stored but are left out here, or they would drag every calculation with them.
  public func recordSpan(now: Date = Date()) throws -> ClosedRange<UInt32>? {
    let found = try integers(
      "SELECT min(unix), max(unix) FROM record WHERE unix BETWEEN ? AND ?",
      [.integer(Int64(Self.earliest)), .integer(Int64(now.timeIntervalSince1970) + 300)])
    guard found.count == 2 else { return nil }
    return UInt32(found[0])...UInt32(found[1])
  }

  public func recordCount() throws -> Int {
    Int(try integers("SELECT count(*) FROM record", []).first ?? 0)
  }

  /// The first recorded second at or after `unix`, for stepping over stretches with no data.
  public func firstRecord(from unix: UInt32) throws -> UInt32? {
    try integers("SELECT min(unix) FROM record WHERE unix >= ?", [.integer(Int64(unix))])
      .first.map(UInt32.init)
  }

  public func readings(in range: Range<UInt32>) throws -> [Reading] {
    try records(in: range).compactMap(Reading.init)
  }

  private func integers(_ sql: String, _ values: [Value]) throws -> [Int64] {
    var statement: OpaquePointer?
    defer { sqlite3_finalize(statement) }
    guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { throw failure(sql) }
    bind(values, to: statement)
    var found: [Int64] = []
    var status = sqlite3_step(statement)
    while status == SQLITE_ROW {
      for column in 0..<sqlite3_column_count(statement)
      where sqlite3_column_type(statement, column) != SQLITE_NULL {
        found.append(sqlite3_column_int64(statement, column))
      }
      status = sqlite3_step(statement)
    }
    guard status == SQLITE_DONE else { throw failure(sql) }
    return found
  }

  public func records(in range: Range<UInt32>) throws -> [HistoryRecord] {
    var statement: OpaquePointer?
    defer { sqlite3_finalize(statement) }
    let sql = "SELECT payload FROM record WHERE unix >= ? AND unix < ? ORDER BY unix, idx"
    guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { throw failure(sql) }
    sqlite3_bind_int64(statement, 1, Int64(range.lowerBound))
    sqlite3_bind_int64(statement, 2, Int64(range.upperBound))
    var found: [HistoryRecord] = []
    var status = sqlite3_step(statement)
    while status == SQLITE_ROW {
      let count = Int(sqlite3_column_bytes(statement, 0))
      if let base = sqlite3_column_blob(statement, 0),
        case .record(let record) = Packet(
          [UInt8](UnsafeRawBufferPointer(start: base, count: count)))
      {
        found.append(record)
      }
      status = sqlite3_step(statement)
    }
    guard status == SQLITE_DONE else { throw failure(sql) }
    return found
  }

  private enum Value {
    case integer(Int64)
    case real(Double)
    case blob([UInt8])
  }

  private func bind(_ values: [Value], to statement: OpaquePointer?) {
    let copy = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
    for (offset, value) in values.enumerated() {
      let at = Int32(offset + 1)
      switch value {
      case .integer(let number): sqlite3_bind_int64(statement, at, number)
      case .real(let number): sqlite3_bind_double(statement, at, number)
      case .blob(let bytes): sqlite3_bind_blob(statement, at, bytes, Int32(bytes.count), copy)
      }
    }
  }

  private func insert(_ sql: String, _ values: [Value]) throws -> Bool {
    if !inTransaction { try execute("BEGIN IMMEDIATE") }
    var statement: OpaquePointer?
    defer { sqlite3_finalize(statement) }
    guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { throw failure(sql) }
    bind(values, to: statement)
    guard sqlite3_step(statement) == SQLITE_DONE else { throw failure(sql) }
    return sqlite3_changes(db) > 0
  }

  /// Asked of SQLite each time, because it may end a transaction itself when the disk fails.
  private var inTransaction: Bool { sqlite3_get_autocommit(db) == 0 }

  func execute(_ sql: String) throws {
    guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw failure(sql) }
  }

  private func failure(_ what: String) -> StoreError {
    StoreError(
      description: "\(what): \(db.map { String(cString: sqlite3_errmsg($0)) } ?? "no database")")
  }
}
