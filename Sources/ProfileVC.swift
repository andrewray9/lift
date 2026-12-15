import UIKit

final class ProfileVC: UITableViewController, UIDocumentPickerDelegate {
    private var importLbs = false

    init() { super.init(style: .grouped) }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        Theme.style(tableView)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tableView.reloadData()
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 3 }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        ["Stats", "Settings", "Data"][section]
    }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { [3, 2, 2][section] }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let db = Store.shared.db
        let c = UITableViewCell(style: .value1, reuseIdentifier: nil)
        Theme.style(c)
        switch (indexPath.section, indexPath.row) {
        case (0, 0):
            c.textLabel?.text = "Workouts"
            c.detailTextLabel?.text = String(db.workouts.count)
        case (0, 1):
            let weekAgo = Date().addingTimeInterval(-7 * 86400)
            c.textLabel?.text = "Last 7 Days"
            c.detailTextLabel?.text = String(db.workouts.filter { $0.start > weekAgo }.count)
        case (0, 2):
            c.textLabel?.text = "Total Volume"
            c.detailTextLabel?.text = Fmt.volume(db.workouts.reduce(0) { $0 + $1.volume })
        case (1, 0):
            c.textLabel?.text = "Use Pounds (lb)"
            let sw = UISwitch()
            sw.isOn = db.useLbs
            sw.onTintColor = Theme.accent
            sw.addTarget(self, action: #selector(unitChanged(_:)), for: .valueChanged)
            c.accessoryView = sw
            c.selectionStyle = .none
        case (1, 1):
            c.textLabel?.text = "Default Rest Timer"
            c.detailTextLabel?.text = db.defaultRest == 0 ? "Off" : Fmt.clock(db.defaultRest)
            c.accessoryType = .disclosureIndicator
        case (2, 0):
            c.textLabel?.text = "Export Workouts (CSV)"
            c.textLabel?.textColor = Theme.accent
        default:
            c.textLabel?.text = "Import Workouts (CSV)"
            c.textLabel?.textColor = Theme.accent
        }
        return c
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == 1 && indexPath.row == 1 {
            let opts: [(String, Int)] = [("Off", 0), ("0:30", 30), ("1:00", 60), ("1:30", 90), ("2:00", 120), ("3:00", 180), ("5:00", 300)]
            var acts: [(String, UIAlertAction.Style, () -> Void)] = []
            for (t, s) in opts {
                acts.append((t, .default, { [weak self] in
                    Store.shared.mutate { $0.defaultRest = s }
                    self?.tableView.reloadData()
                }))
            }
            sheet("Default Rest Timer", acts, source: tableView.cellForRow(at: indexPath))
        } else if indexPath.section == 2 {
            if indexPath.row == 0 { export(from: tableView.cellForRow(at: indexPath)) } else { startImport(from: tableView.cellForRow(at: indexPath)) }
        }
    }

    private func startImport(from source: UIView?) {
        sheet("Are the weights in this file in kg or lb?", [
            ("Kilograms (kg)", .default, { [weak self] in self?.pickFile(lbs: false) }),
            ("Pounds (lb)", .default, { [weak self] in self?.pickFile(lbs: true) })
        ], source: source)
    }

    private func pickFile(lbs: Bool) {
        importLbs = lbs
        let p = UIDocumentPickerViewController(documentTypes: ["public.comma-separated-values-text", "public.text", "public.data"], in: .import)
        p.delegate = self
        DispatchQueue.main.async { self.present(p, animated: true) }
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { return }
        var text: String?
        if let t = try? String(contentsOf: url, encoding: .utf8) { text = t }
        else if let t = try? String(contentsOf: url, encoding: .isoLatin1) { text = t }
        let lbs = importLbs
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            guard let text = text else { self.alert("Couldn't Read File"); return }
            do {
                let r = try Importer.run(text: text, lbs: lbs)
                var msg = "Imported \(r.workouts) workouts (\(r.sets) sets)."
                if r.duplicates > 0 { msg += "\n\(r.duplicates) already in the app were skipped." }
                if r.newExercises > 0 { msg += "\n\(r.newExercises) new exercises were added." }
                if r.skippedRows > 0 { msg += "\n\(r.skippedRows) rows had no weight or reps and were skipped." }
                self.alert("Import Complete", msg)
                self.tableView.reloadData()
            } catch ImportError.noColumns {
                self.alert("Unrecognized File", "Expected columns: Date, Workout Name, Exercise Name, Set Order, Weight, Reps.")
            } catch {
                self.alert("Import Failed", "The file is empty or isn't a workout CSV.")
            }
        }
    }

    @objc private func unitChanged(_ s: UISwitch) {
        Store.shared.mutate { $0.useLbs = s.isOn }
        tableView.reloadData()
    }

    private func esc(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }

    private func export(from source: UIView?) {
        var rows = ["Date,Workout Name,Duration,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,Notes,Workout Notes,RPE"]
        for w in Store.shared.db.workouts {
            for e in w.exercises {
                var n = 0
                for s in e.sets where s.done {
                    var order = s.type.tag
                    if s.type == .normal { n += 1; order = String(n) }
                    let f: [String] = [esc(Fmt.csvFmt.string(from: w.start)), esc(w.name), esc(Fmt.duration(w.duration)),
                                       esc(Store.shared.name(e.exerciseID)), order, Fmt.weight(s.weight), String(s.reps),
                                       "0", "0", esc(e.note), esc(w.note), ""]
                    rows.append(f.joined(separator: ","))
                }
            }
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("lift-workouts.csv")
        do {
            try rows.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
        } catch {
            alert("Export Failed", error.localizedDescription)
            return
        }
        let vc = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        if let p = vc.popoverPresentationController {
            let v: UIView = source ?? view
            p.sourceView = v
            p.sourceRect = v.bounds
        }
        present(vc, animated: true)
    }
}
