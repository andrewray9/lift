import UIKit

final class HistoryVC: UITableViewController {
    private var items: [Workout] = []

    init() { super.init(style: .plain) }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        Theme.style(tableView)
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 100
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        items = Store.shared.db.workouts.reversed()
        let l = UILabel()
        l.text = "No workouts yet.\nFinish one and it shows up here."
        l.numberOfLines = 0
        l.textAlignment = .center
        l.textColor = Theme.sub
        tableView.backgroundView = items.isEmpty ? l : nil
        tableView.reloadData()
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { items.count }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let w = items[indexPath.row]
        let c = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        Theme.style(c)
        c.accessoryType = .disclosureIndicator
        c.textLabel?.text = w.name
        c.textLabel?.font = UIFont.boldSystemFont(ofSize: 17)
        c.detailTextLabel?.numberOfLines = 0
        var lines = w.exercises.prefix(5).map { String($0.sets.count) + " × " + Store.shared.name($0.exerciseID) }
        if w.exercises.count > 5 { lines.append("+ \(w.exercises.count - 5) more") }
        let head = Fmt.dateFmt.string(from: w.start) + " · " + Fmt.duration(w.duration) + " · " + Fmt.volume(w.volume)
        c.detailTextLabel?.text = head + "\n" + lines.joined(separator: "\n")
        return c
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        navigationController?.pushViewController(WorkoutDetailVC(workout: items[indexPath.row]), animated: true)
    }

    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }
        let id = items[indexPath.row].id
        Store.shared.mutate { $0.workouts.removeAll { $0.id == id } }
        items.remove(at: indexPath.row)
        tableView.deleteRows(at: [indexPath], with: .automatic)
    }
}

final class WorkoutDetailVC: UITableViewController {
    private let workout: Workout

    init(workout: Workout) {
        self.workout = workout
        super.init(style: .grouped)
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = workout.name
        Theme.style(tableView)
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "•••", style: .plain, target: self, action: #selector(menu))
        let l = UILabel(frame: CGRect(x: 16, y: 0, width: 288, height: 52))
        l.autoresizingMask = .flexibleWidth
        l.numberOfLines = 2
        l.font = UIFont.systemFont(ofSize: 14)
        l.textColor = Theme.sub
        l.text = Fmt.dateFmt.string(from: workout.start) + "\n" + Fmt.duration(workout.duration) + " · " + Fmt.volume(workout.volume)
        let h = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 56))
        h.addSubview(l)
        tableView.tableHeaderView = h
    }

    override func numberOfSections(in tableView: UITableView) -> Int { workout.exercises.count }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { workout.exercises[section].sets.count }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        Store.shared.name(workout.exercises[section].exerciseID)
    }
    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        let n = workout.exercises[section].note
        return n.isEmpty ? nil : "Note: " + n
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let ex = workout.exercises[indexPath.section]
        let s = ex.sets[indexPath.row]
        let c = UITableViewCell(style: .value1, reuseIdentifier: nil)
        Theme.style(c)
        c.selectionStyle = .none
        var n = 0
        for i in 0...indexPath.row where ex.sets[i].type == .normal { n += 1 }
        c.textLabel?.text = s.type == .normal ? "Set \(n)" : s.type.title
        c.detailTextLabel?.text = Fmt.weight(s.weight) + " " + Fmt.unit + " × " + String(s.reps)
        return c
    }

    @objc private func menu() {
        sheet(nil, [
            ("Repeat Workout", .default, { [weak self] in
                guard let self = self else { return }
                var w = Workout(name: self.workout.name)
                w.exercises = Store.shared.freshCopy(self.workout.exercises)
                self.launch(w)
            }),
            ("Save as Template", .default, { [weak self] in
                guard let self = self else { return }
                self.prompt("Template Name", text: self.workout.name) { t in
                    if t.isEmpty { return }
                    let tpl = Template(name: t, exercises: Store.shared.freshCopy(self.workout.exercises))
                    Store.shared.mutate { $0.templates.append(tpl) }
                    self.alert("Template Saved")
                }
            }),
            ("Delete Workout", .destructive, { [weak self] in
                guard let self = self else { return }
                self.confirm("Delete Workout?", nil, "Delete", destructive: true) {
                    let id = self.workout.id
                    Store.shared.mutate { $0.workouts.removeAll { $0.id == id } }
                    self.navigationController?.popViewController(animated: true)
                }
            })
        ])
    }
}
