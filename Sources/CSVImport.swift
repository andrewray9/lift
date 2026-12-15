import Foundation

enum CSV {
    static func parse(_ text: String, delimiter: Character) -> [[String]] {
        var t = text
        if t.unicodeScalars.first == "\u{FEFF}" { t.unicodeScalars.removeFirst() }
        let chars = Array(t)
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if inQuotes {
                if c == "\"" {
                    if i + 1 < chars.count && chars[i + 1] == "\"" { field.append("\""); i += 1 } else { inQuotes = false }
                } else {
                    field.append(c)
                }
            } else if c == "\"" {
                inQuotes = true
            } else if c == delimiter {
                row.append(field); field = ""
            } else if c.isNewline {
                row.append(field); field = ""
                if !(row.count == 1 && row[0].isEmpty) { rows.append(row) }
                row = []
            } else {
                field.append(c)
            }
            i += 1
        }
        if !field.isEmpty || !row.isEmpty {
            row.append(field)
            rows.append(row)
        }
        return rows
    }
}

struct ImportResult {
    var workouts = 0
    var sets = 0
    var duplicates = 0
    var skippedRows = 0
    var newExercises = 0
}

enum ImportError: Error {
    case empty
    case noColumns
}

enum Importer {
    private static let dateFormats = ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd"]

    private static let formatters: [DateFormatter] = {
        var out: [DateFormatter] = []
        for fmt in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd"] {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = fmt
            out.append(f)
        }
        return out
    }()

    private static func parseDate(_ s: String) -> Date? {
        for f in formatters { if let d = f.date(from: s) { return d } }
        return nil
    }

    static func parseDuration(_ s: String) -> TimeInterval {
        if let n = Double(s) { return n }
        if s.contains(":") {
            var total = 0.0
            for p in s.split(separator: ":") { total = total * 60 + (Double(p) ?? 0) }
            return total
        }
        var total = 0.0
        var num = ""
        for c in s {
            if c.isNumber || c == "." {
                num.append(c)
            } else if c == "h" || c == "H" {
                total += (Double(num) ?? 0) * 3600; num = ""
            } else if c == "m" || c == "M" {
                total += (Double(num) ?? 0) * 60; num = ""
            } else if c == "s" || c == "S" {
                total += Double(num) ?? 0; num = ""
            }
        }
        return total
    }

    private struct Draft {
        var start: Date
        var name: String
        var duration: TimeInterval
        var note: String
        var order: [String] = []
        var sets: [String: [WorkoutSet]] = [:]
        var notes: [String: String] = [:]
    }

    private static func key(_ d: Date, _ name: String) -> String {
        return String(Int(d.timeIntervalSince1970)) + "|" + name.lowercased()
    }

    static func run(text: String, lbs: Bool) throws -> ImportResult {
        let line = text.prefix(while: { !$0.isNewline })
        let commas = line.filter { $0 == "," }.count
        let semis = line.filter { $0 == ";" }.count
        let tabs = line.filter { $0 == "\t" }.count
        let delim: Character = (semis > commas && semis >= tabs) ? ";" : (tabs > commas ? "\t" : ",")

        let rows = CSV.parse(text, delimiter: delim)
        guard rows.count > 1 else { throw ImportError.empty }
        let head = rows[0].map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        func col(_ test: (String) -> Bool) -> Int? { return head.firstIndex(where: test) }
        guard let cDate = col({ $0 == "date" }),
              let cName = col({ $0 == "workout name" }),
              let cEx = col({ $0 == "exercise name" }) else { throw ImportError.noColumns }
        let cDur = col({ $0.hasPrefix("duration") })
        let cOrder = col({ $0 == "set order" })
        let cW = col({ $0.hasPrefix("weight") })
        let cR = col({ $0 == "reps" })
        let cNote = col({ $0 == "notes" })
        let cWNote = col({ $0 == "workout notes" })

        var result = ImportResult()
        var drafts: [String: Draft] = [:]
        var keys: [String] = []
        var dateCache: [String: Date] = [:]

        for r in rows.dropFirst() {
            func f(_ i: Int?) -> String {
                guard let i = i, i < r.count else { return "" }
                return r[i].trimmingCharacters(in: .whitespacesAndNewlines)
            }
            let exName = f(cEx)
            let order = f(cOrder)
            if exName.isEmpty || order.lowercased().contains("rest") { result.skippedRows += 1; continue }
            let dateStr = f(cDate)
            var start = dateCache[dateStr]
            if start == nil { start = parseDate(dateStr); if let s = start { dateCache[dateStr] = s } }
            guard let when = start else { result.skippedRows += 1; continue }

            var type = SetType.normal
            switch order.uppercased() {
            case "W": type = .warmup
            case "D": type = .drop
            case "F": type = .failure
            default: break
            }
            let wv = Double(f(cW).replacingOccurrences(of: ",", with: ".")) ?? 0
            let reps = Int(Double(f(cR).replacingOccurrences(of: ",", with: ".")) ?? 0)
            if wv <= 0 && reps <= 0 { result.skippedRows += 1; continue }

            var set = WorkoutSet()
            set.weight = lbs ? wv / Fmt.lb : wv
            set.reps = reps
            set.type = type
            set.done = true

            let wName = f(cName).isEmpty ? "Workout" : f(cName)
            let k = dateStr + "|" + wName
            if drafts[k] == nil {
                drafts[k] = Draft(start: when, name: wName, duration: parseDuration(f(cDur)), note: f(cWNote))
                keys.append(k)
            }
            if drafts[k]!.sets[exName] == nil { drafts[k]!.order.append(exName) }
            drafts[k]!.sets[exName, default: []].append(set)
            let n = f(cNote)
            if !n.isEmpty { drafts[k]!.notes[exName] = n }
        }

        var exByName: [String: Exercise] = [:]
        for e in Store.shared.db.exercises { exByName[e.name.lowercased()] = e }
        var newEx: [Exercise] = []
        func resolve(_ name: String) -> Exercise {
            if let e = exByName[name.lowercased()] { return e }
            var equipment = "Other"
            if let open = name.lastIndex(of: "("), name.hasSuffix(")") {
                let inner = String(name[name.index(after: open)..<name.index(before: name.endIndex)]).lowercased()
                if let m = Seed.equipment.first(where: { $0.lowercased() == inner }) { equipment = m }
            }
            let e = Exercise(id: UUID().uuidString, name: name, muscle: "Other", equipment: equipment, custom: true)
            exByName[name.lowercased()] = e
            newEx.append(e)
            return e
        }

        var existing = Set<String>()
        for w in Store.shared.db.workouts { existing.insert(key(w.start, w.name)) }

        var imported: [Workout] = []
        for k in keys {
            guard let d = drafts[k] else { continue }
            if existing.contains(key(d.start, d.name)) { result.duplicates += 1; continue }
            var w = Workout(name: d.name)
            w.start = d.start
            w.end = d.start.addingTimeInterval(d.duration)
            w.note = d.note
            for name in d.order {
                let ex = resolve(name)
                let sets = d.sets[name] ?? []
                w.exercises.append(WorkoutExercise(exerciseID: ex.id, sets: sets, note: d.notes[name] ?? "", rest: Store.shared.db.defaultRest))
                result.sets += sets.count
            }
            imported.append(w)
        }
        result.workouts = imported.count
        result.newExercises = newEx.count

        Store.shared.mutate { db in
            db.exercises.append(contentsOf: newEx)
            db.workouts.append(contentsOf: imported)
            db.workouts.sort { $0.start < $1.start }
        }
        return result
    }
}
