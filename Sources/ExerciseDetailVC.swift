import UIKit

final class ChartView: UIView {
    var points: [(Date, Double)] = [] { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = Theme.card
        contentMode = .redraw
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func draw(_ rect: CGRect) {
        let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 11), .foregroundColor: Theme.sub]
        guard !points.isEmpty else {
            ("No data yet" as NSString).draw(at: CGPoint(x: 16, y: bounds.midY - 8), withAttributes: attrs)
            return
        }
        let plot = CGRect(x: 44, y: 16, width: bounds.width - 60, height: bounds.height - 44)
        let vals = points.map { $0.1 }
        var lo = vals.min() ?? 0, hi = vals.max() ?? 1
        if hi - lo < 0.001 { lo -= 1; hi += 1 } else { let pad = (hi - lo) * 0.1; lo -= pad; hi += pad }
        lo = max(lo, 0)
        if hi - lo < 0.001 { hi = lo + 1 }
        let t0 = points.first!.0.timeIntervalSince1970
        let t1 = points.last!.0.timeIntervalSince1970
        func px(_ d: Date) -> CGFloat {
            t1 - t0 < 1 ? plot.midX : plot.minX + CGFloat((d.timeIntervalSince1970 - t0) / (t1 - t0)) * plot.width
        }
        func py(_ v: Double) -> CGFloat { plot.maxY - CGFloat((v - lo) / (hi - lo)) * plot.height }

        for i in 0...3 {
            let v = lo + (hi - lo) * Double(i) / 3
            let y = py(v)
            let g = UIBezierPath()
            g.move(to: CGPoint(x: plot.minX, y: y)); g.addLine(to: CGPoint(x: plot.maxX, y: y))
            UIColor(white: 0.25, alpha: 1).setStroke()
            g.lineWidth = 0.5
            g.stroke()
            (String(format: "%.0f", v) as NSString).draw(at: CGPoint(x: 6, y: y - 7), withAttributes: attrs)
        }
        let line = UIBezierPath()
        for (i, p) in points.enumerated() {
            let pt = CGPoint(x: px(p.0), y: py(p.1))
            if i == 0 { line.move(to: pt) } else { line.addLine(to: pt) }
        }
        Theme.accent.setStroke()
        line.lineWidth = 2
        line.stroke()
        Theme.accent.setFill()
        for p in points {
            UIBezierPath(ovalIn: CGRect(x: px(p.0) - 3.5, y: py(p.1) - 3.5, width: 7, height: 7)).fill()
        }
        let a = Fmt.shortFmt.string(from: points.first!.0) as NSString
        let b = Fmt.shortFmt.string(from: points.last!.0) as NSString
        a.draw(at: CGPoint(x: plot.minX, y: plot.maxY + 8), withAttributes: attrs)
        if points.count > 1 {
            let w = b.size(withAttributes: attrs).width
            b.draw(at: CGPoint(x: plot.maxX - w, y: plot.maxY + 8), withAttributes: attrs)
        }
    }
}

final class ExerciseDetailVC: UITableViewController {
    private let exercise: Exercise
    private var hist: [(Workout, WorkoutExercise)] = []
    private let chart = ChartView()
    private let seg = UISegmentedControl(items: ["Est. 1RM", "Max Weight", "Volume"])
    private var records: [(String, String)] = []

    init(exercise: Exercise) {
        self.exercise = exercise
        super.init(style: .grouped)
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = exercise.name
        Theme.style(tableView)
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 60
        hist = Store.shared.history(for: exercise.id)
        buildRecords()

        let head = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 256))
        chart.frame = CGRect(x: 0, y: 0, width: 320, height: 204)
        chart.autoresizingMask = .flexibleWidth
        seg.frame = CGRect(x: 16, y: 214, width: 288, height: 32)
        seg.autoresizingMask = .flexibleWidth
        seg.tintColor = Theme.accent
        seg.selectedSegmentIndex = 0
        seg.addTarget(self, action: #selector(metricChanged), for: .valueChanged)
        head.addSubview(chart)
        head.addSubview(seg)
        tableView.tableHeaderView = head
        metricChanged()
    }

    private func buildRecords() {
        var heaviest: (Double, Int)?
        var best1: (Double, Double, Int)?
        var bestSet: (Double, WorkoutSet)?
        var bestSession = 0.0
        for (_, e) in hist {
            var vol = 0.0
            for s in e.sets where s.done && s.type != .warmup && s.reps > 0 {
                if heaviest == nil || s.weight > heaviest!.0 { heaviest = (s.weight, s.reps) }
                let r = est1RM(s.weight, s.reps)
                if best1 == nil || r > best1!.0 { best1 = (r, s.weight, s.reps) }
                let v = s.weight * Double(s.reps)
                if bestSet == nil || v > bestSet!.0 { bestSet = (v, s) }
                vol += v
            }
            bestSession = max(bestSession, vol)
        }
        records = [
            ("Heaviest Weight", heaviest.map { Fmt.weight($0.0) + " " + Fmt.unit + " × " + String($0.1) } ?? "—"),
            ("Best Est. 1RM", best1.map { Fmt.weight($0.0) + " " + Fmt.unit } ?? "—"),
            ("Best Set Volume", bestSet.map { Fmt.setLine($0.1) } ?? "—"),
            ("Best Session Volume", bestSession > 0 ? Fmt.volume(bestSession) : "—"),
            ("Sessions", String(hist.count))
        ]
    }

    @objc private func metricChanged() {
        var pts: [(Date, Double)] = []
        for (w, e) in hist.reversed() {
            let sets = e.sets.filter { $0.done && $0.type != .warmup && $0.reps > 0 }
            if sets.isEmpty { continue }
            let v: Double
            switch seg.selectedSegmentIndex {
            case 0: v = sets.map { est1RM($0.weight, $0.reps) }.max() ?? 0
            case 1: v = sets.map { $0.weight }.max() ?? 0
            default: v = sets.reduce(0) { $0 + $1.weight * Double($1.reps) }
            }
            pts.append((w.start, Fmt.disp(v)))
        }
        chart.points = pts
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 2 }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? "Personal Records" : "History"
    }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? records.count : hist.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if indexPath.section == 0 {
            let c = UITableViewCell(style: .value1, reuseIdentifier: nil)
            Theme.style(c)
            c.selectionStyle = .none
            c.textLabel?.text = records[indexPath.row].0
            c.detailTextLabel?.text = records[indexPath.row].1
            return c
        }
        let (w, e) = hist[indexPath.row]
        let c = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        Theme.style(c)
        c.selectionStyle = .none
        c.textLabel?.text = Fmt.dateFmt.string(from: w.start)
        c.detailTextLabel?.numberOfLines = 0
        c.detailTextLabel?.text = e.sets.map { Fmt.setLine($0) }.joined(separator: "\n")
        return c
    }
}
