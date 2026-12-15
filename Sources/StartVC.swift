import UIKit

final class StartVC: UITableViewController {
    init() { super.init(style: .grouped) }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private var hasActive: Bool { Store.shared.db.active != nil }
    private var templates: [Template] { Store.shared.db.templates }

    override func viewDidLoad() {
        super.viewDidLoad()
        Theme.style(tableView)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tableView.reloadData()
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 2 }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? "Quick Start" : "Templates"
    }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? (hasActive ? 2 : 1) : templates.count + 1
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let c = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        Theme.style(c)
        if indexPath.section == 0 {
            if hasActive && indexPath.row == 0 {
                c.textLabel?.text = "Resume Workout"
                c.textLabel?.textColor = Theme.green
                c.detailTextLabel?.text = Store.shared.db.active?.name
            } else {
                c.textLabel?.text = "Start Empty Workout"
                c.textLabel?.textColor = Theme.accent
            }
            c.textLabel?.font = UIFont.boldSystemFont(ofSize: 17)
            return c
        }
        if indexPath.row == templates.count {
            c.textLabel?.text = "+ New Template"
            c.textLabel?.textColor = Theme.accent
            return c
        }
        let t = templates[indexPath.row]
        c.textLabel?.text = t.name
        c.detailTextLabel?.text = t.exercises.map { Store.shared.name($0.exerciseID) }.joined(separator: ", ")
        c.accessoryType = .detailButton
        return c
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == 0 {
            if hasActive && indexPath.row == 0 { resumeActive() } else {
                launch(Workout(name: Store.shared.newWorkoutName()))
            }
            return
        }
        if indexPath.row == templates.count { newTemplate(); return }
        let t = templates[indexPath.row]
        launch(Workout(name: t.name, exercises: Store.shared.freshCopy(t.exercises)))
    }

    override func tableView(_ tableView: UITableView, accessoryButtonTappedForRowWith indexPath: IndexPath) {
        guard indexPath.section == 1, indexPath.row < templates.count else { return }
        let t = templates[indexPath.row]
        sheet(t.name, [
            ("Rename", .default, { [weak self] in
                self?.prompt("Rename Template", text: t.name) { n in
                    if n.isEmpty { return }
                    Store.shared.mutate { db in
                        if let i = db.templates.firstIndex(where: { $0.id == t.id }) { db.templates[i].name = n }
                    }
                    self?.tableView.reloadData()
                }
            }),
            ("Delete", .destructive, { [weak self] in
                Store.shared.mutate { $0.templates.removeAll { $0.id == t.id } }
                self?.tableView.reloadData()
            })
        ], source: tableView.cellForRow(at: indexPath))
    }

    override func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        indexPath.section == 1 && indexPath.row < templates.count
    }

    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }
        let id = templates[indexPath.row].id
        Store.shared.mutate { $0.templates.removeAll { $0.id == id } }
        tableView.reloadData()
    }

    private func newTemplate() {
        prompt("New Template", placeholder: "Template name", ok: "Next") { [weak self] name in
            guard let self = self, !name.isEmpty else { return }
            let pick = ExerciseListVC()
            pick.pickHandler = { exs in
                let wes = exs.map { WorkoutExercise(exerciseID: $0.id, sets: [WorkoutSet(), WorkoutSet(), WorkoutSet()], rest: Store.shared.db.defaultRest) }
                Store.shared.mutate { $0.templates.append(Template(name: name, exercises: wes)) }
                self.tableView.reloadData()
            }
            self.present(UINavigationController(rootViewController: pick), animated: true)
        }
    }
}
