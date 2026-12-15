import Foundation

enum SetType: String, Codable, CaseIterable {
    case normal, warmup, drop, failure
    var tag: String {
        switch self {
        case .normal: return ""
        case .warmup: return "W"
        case .drop: return "D"
        case .failure: return "F"
        }
    }
    var title: String {
        switch self {
        case .normal: return "Normal Set"
        case .warmup: return "Warm-up Set"
        case .drop: return "Drop Set"
        case .failure: return "Failure Set"
        }
    }
}

struct Exercise: Codable {
    var id: String
    var name: String
    var muscle: String
    var equipment: String
    var custom: Bool
}

struct WorkoutSet: Codable {
    var id: String = UUID().uuidString
    var weight: Double = 0   // always stored in kg
    var reps: Int = 0
    var type: SetType = .normal
    var done: Bool = false
}

struct WorkoutExercise: Codable {
    var id: String = UUID().uuidString
    var exerciseID: String
    var sets: [WorkoutSet] = []
    var note: String = ""
    var rest: Int = 90
}

struct Workout: Codable {
    var id: String = UUID().uuidString
    var name: String
    var start: Date = Date()
    var end: Date?
    var note: String = ""
    var exercises: [WorkoutExercise] = []

    var volume: Double {
        var v = 0.0
        for e in exercises { for s in e.sets where s.done && s.type != .warmup { v += s.weight * Double(s.reps) } }
        return v
    }
    var duration: TimeInterval { (end ?? Date()).timeIntervalSince(start) }
}

struct Template: Codable {
    var id: String = UUID().uuidString
    var name: String
    var exercises: [WorkoutExercise]
}

func est1RM(_ w: Double, _ r: Int) -> Double { r <= 1 ? w : w * (1 + Double(r) / 30.0) }

final class Store {
    static let shared = Store()

    struct DB: Codable {
        var exercises: [Exercise] = []
        var workouts: [Workout] = []
        var templates: [Template] = []
        var active: Workout?
        var useLbs: Bool = false
        var defaultRest: Int = 90
    }

    private(set) var db = DB()
    private let url: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Lift", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true, attributes: nil)
        url = base.appendingPathComponent("lift.json")
        if let d = try? Data(contentsOf: url), let x = try? JSONDecoder().decode(DB.self, from: d) {
            db = x
        } else {
            db.exercises = Seed.exercises
            save()
        }
    }

    func save() {
        if let d = try? JSONEncoder().encode(db) { try? d.write(to: url, options: .atomic) }
    }

    func mutate(_ f: (inout DB) -> Void) {
        f(&db)
        save()
    }

    func exercise(_ id: String) -> Exercise? { db.exercises.first { $0.id == id } }
    func name(_ id: String) -> String { exercise(id)?.name ?? "Unknown Exercise" }

    func previousSets(_ exID: String, excluding wid: String?) -> [WorkoutSet] {
        for w in db.workouts.reversed() where w.id != wid {
            if let e = w.exercises.first(where: { $0.exerciseID == exID }) {
                let s = e.sets.filter { $0.done }
                if !s.isEmpty { return s }
            }
        }
        return []
    }

    func history(for id: String) -> [(Workout, WorkoutExercise)] {
        var out: [(Workout, WorkoutExercise)] = []
        for w in db.workouts.reversed() {
            for e in w.exercises where e.exerciseID == id { out.append((w, e)) }
        }
        return out
    }

    func freshCopy(_ exs: [WorkoutExercise]) -> [WorkoutExercise] {
        return exs.map { e in
            var n = e
            n.id = UUID().uuidString
            n.sets = e.sets.map { s in
                var x = s
                x.id = UUID().uuidString
                x.done = false
                return x
            }
            return n
        }
    }

    func newWorkoutName() -> String {
        let h = Calendar.current.component(.hour, from: Date())
        switch h {
        case 5..<12: return "Morning Workout"
        case 12..<17: return "Afternoon Workout"
        case 17..<22: return "Evening Workout"
        default: return "Night Workout"
        }
    }
}

enum Seed {
    static let muscles = ["Chest", "Back", "Shoulders", "Biceps", "Triceps", "Legs", "Glutes", "Core", "Cardio", "Full Body", "Other"]
    static let equipment = ["Barbell", "Dumbbell", "Machine", "Cable", "Bodyweight", "Kettlebell", "Band", "Other"]

    static var exercises: [Exercise] {
        return seedRaw.split(separator: "\n").compactMap { line in
            let p = line.split(separator: "|").map(String.init)
            guard p.count == 3 else { return nil }
            return Exercise(id: "seed:" + p[0], name: p[0], muscle: p[1], equipment: p[2], custom: false)
        }
    }
}

let seedRaw = """
Bench Press (Barbell)|Chest|Barbell
Incline Bench Press (Barbell)|Chest|Barbell
Bench Press (Dumbbell)|Chest|Dumbbell
Incline Bench Press (Dumbbell)|Chest|Dumbbell
Chest Fly (Dumbbell)|Chest|Dumbbell
Chest Fly (Cable)|Chest|Cable
Chest Press (Machine)|Chest|Machine
Push Up|Chest|Bodyweight
Chest Dip|Chest|Bodyweight
Deadlift (Barbell)|Back|Barbell
Romanian Deadlift (Barbell)|Legs|Barbell
Bent Over Row (Barbell)|Back|Barbell
One Arm Row (Dumbbell)|Back|Dumbbell
Seated Row (Cable)|Back|Cable
Lat Pulldown (Cable)|Back|Cable
Pull Up|Back|Bodyweight
Chin Up|Back|Bodyweight
T-Bar Row|Back|Barbell
Face Pull (Cable)|Shoulders|Cable
Shrug (Barbell)|Back|Barbell
Shrug (Dumbbell)|Back|Dumbbell
Overhead Press (Barbell)|Shoulders|Barbell
Overhead Press (Dumbbell)|Shoulders|Dumbbell
Seated Shoulder Press (Machine)|Shoulders|Machine
Lateral Raise (Dumbbell)|Shoulders|Dumbbell
Lateral Raise (Cable)|Shoulders|Cable
Front Raise (Dumbbell)|Shoulders|Dumbbell
Rear Delt Fly (Dumbbell)|Shoulders|Dumbbell
Rear Delt Fly (Machine)|Shoulders|Machine
Upright Row (Barbell)|Shoulders|Barbell
Bicep Curl (Barbell)|Biceps|Barbell
Bicep Curl (Dumbbell)|Biceps|Dumbbell
Hammer Curl (Dumbbell)|Biceps|Dumbbell
Preacher Curl (Barbell)|Biceps|Barbell
Incline Curl (Dumbbell)|Biceps|Dumbbell
Bicep Curl (Cable)|Biceps|Cable
Tricep Pushdown (Cable)|Triceps|Cable
Skullcrusher (Barbell)|Triceps|Barbell
Overhead Tricep Extension (Dumbbell)|Triceps|Dumbbell
Close Grip Bench Press (Barbell)|Triceps|Barbell
Tricep Dip|Triceps|Bodyweight
Squat (Barbell)|Legs|Barbell
Front Squat (Barbell)|Legs|Barbell
Goblet Squat (Dumbbell)|Legs|Dumbbell
Leg Press (Machine)|Legs|Machine
Hack Squat (Machine)|Legs|Machine
Leg Extension (Machine)|Legs|Machine
Leg Curl (Machine)|Legs|Machine
Lunge (Dumbbell)|Legs|Dumbbell
Bulgarian Split Squat (Dumbbell)|Legs|Dumbbell
Calf Raise (Machine)|Legs|Machine
Standing Calf Raise (Barbell)|Legs|Barbell
Hip Thrust (Barbell)|Glutes|Barbell
Glute Bridge|Glutes|Bodyweight
Cable Kickback|Glutes|Cable
Hip Abductor (Machine)|Glutes|Machine
Crunch|Core|Bodyweight
Plank|Core|Bodyweight
Hanging Leg Raise|Core|Bodyweight
Cable Crunch|Core|Cable
Russian Twist|Core|Bodyweight
Ab Wheel Rollout|Core|Other
Kettlebell Swing|Full Body|Kettlebell
Clean and Jerk (Barbell)|Full Body|Barbell
Burpee|Full Body|Bodyweight
Running|Cardio|Other
Cycling|Cardio|Machine
Rowing (Machine)|Cardio|Machine
"""
