import UIKit

final class ExerciseListVC: UITableViewController, UISearchResultsUpdating {
    var pickHandler: (([Exercise]) -> Void)?
    private var selected: [String] = []
    private var sections: [(String, [Exercise])] = []
    private let search = UISearchController(searchResultsController: nil)
    private var query = ""
    private var addBtn: UIBarButtonItem?

    init() { super.init(style: .plain) }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        if pickHandler != nil { title = "Add Exercise" } else if title == nil { title = "Exercises" }
        Theme.style(tableView)
        tableView.sectionIndexColor = Theme.accent
        tableView.sectionIndexBackgroundColor = Theme.bg
        search.searchResultsUpdater = self
        search.obscuresBackgroundDuringPresentation = false
        search.searchBar.barStyle = .black
        search.searchBar.tintColor = Theme.accent
        navigationItem.searchController = search
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true

        let plus = UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(newExercise))
        if pickHandler != nil {
            navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .cancel, target: self, action: #selector(cancelPick))
            let a = UIBarButtonItem(title: "Add", style: .done, target: self, action: #selector(commitPick))
            a.isEnabled = false
            addBtn = a
            navigationItem.rightBarButtonItems = [a, plus]
        } else {
            navigationItem.rightBarButtonItem = plus
        }
        reload()
    }

    func updateSearchResults(for searchController: UISearchController) {
        query = searchController.searchBar.text ?? ""
        reload()
    }

    private func reload() {
        let q = query.lowercased()
        let all = Store.shared.db.exercises.filter {
            q.isEmpty || $0.name.lowercased().contains(q) || $0.muscle.lowercased().contains(q) || $0.equipment.lowercased().contains(q)
        }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        let g = Dictionary(grouping: all) { String($0.name.prefix(1)).uppercased() }
        sections = g.keys.sorted().map { ($0, g[$0] ?? []) }
        tableView.reloadData()
    }

    override func numberOfSections(in tableView: UITableView) -> Int { sections.count }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { sections[section].1.count }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? { sections[section].0 }
    override func sectionIndexTitles(for tableView: UITableView) -> [String]? { sections.map { $0.0 } }

    override func tableView(_ tableView: UITableView, willDisplayHeaderView view: UIView, forSection section: Int) {
        (view as? UITableViewHeaderFooterView)?.textLabel?.textColor = Theme.sub
        (view as? UITableViewHeaderFooterView)?.contentView.backgroundColor = UIColor(white: 0.09, alpha: 1)
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let ex = sections[indexPath.section].1[indexPath.row]
        let c = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        Theme.style(c)
        c.textLabel?.text = ex.name
        c.detailTextLabel?.text = ex.muscle + " · " + ex.equipment + (ex.custom ? " · Custom" : "")
        if pickHandler != nil {
            c.accessoryType = selected.contains(ex.id) ? .checkmark : .none
        } else {
            c.accessoryType = .disclosureIndicator
        }
        return c
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let ex = sections[indexPath.section].1[indexPath.row]
        if pickHandler != nil {
            if let i = selected.firstIndex(of: ex.id) { selected.remove(at: i) } else { selected.append(ex.id) }
            addBtn?.isEnabled = !selected.isEmpty
            addBtn?.title = selected.isEmpty ? "Add" : "Add (\(selected.count))"
            tableView.reloadRows(at: [indexPath], with: .none)
        } else {
            navigationController?.pushViewController(ExerciseDetailVC(exercise: ex), animated: true)
        }
    }

    override func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        sections[indexPath.section].1[indexPath.row].custom
    }

    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }
        let ex = sections[indexPath.section].1[indexPath.row]
        Store.shared.mutate { $0.exercises.removeAll { $0.id == ex.id } }
        reload()
    }

    @objc private func cancelPick() { dismiss(animated: true) }

    @objc private func commitPick() {
        let exs = selected.compactMap { Store.shared.exercise($0) }
        let h = pickHandler
        dismiss(animated: true) { h?(exs) }
    }

    @objc private func newExercise() {
        prompt("New Exercise", placeholder: "Name", ok: "Next") { [weak self] name in
            guard let self = self, !name.isEmpty else { return }
            self.choose("Muscle Group", Seed.muscles) { m in
                self.choose("Equipment", Seed.equipment) { e in
                    let ex = Exercise(id: UUID().uuidString, name: name, muscle: m, equipment: e, custom: true)
                    Store.shared.mutate { $0.exercises.append(ex) }
                    self.reload()
                }
            }
        }
    }
}
