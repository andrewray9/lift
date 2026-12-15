import UIKit
import AudioToolbox

final class SetCell: UITableViewCell {
    let typeBtn = UIButton(type: .system)
    let prevLabel = UILabel()
    let weightField = UITextField()
    let repsField = UITextField()
    let doneBtn = UIButton(type: .system)
    var onType: (() -> Void)?
    var onWeight: ((String) -> Void)?
    var onReps: ((String) -> Void)?
    var onDone: (() -> Void)?

    static func columns(_ w: CGFloat) -> [CGRect] {
        let h: CGFloat = 36, y: CGFloat = 4
        let done = CGRect(x: w - 52, y: y, width: 44, height: h)
        let reps = CGRect(x: done.minX - 8 - 60, y: y, width: 60, height: h)
        let weight = CGRect(x: reps.minX - 8 - 72, y: y, width: 72, height: h)
        let type = CGRect(x: 8, y: y, width: 40, height: h)
        let prev = CGRect(x: 54, y: y, width: max(0, weight.minX - 58), height: h)
        return [type, prev, weight, reps, done]
    }

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        typeBtn.titleLabel?.font = UIFont.boldSystemFont(ofSize: 16)
        typeBtn.addTarget(self, action: #selector(typeTapped), for: .touchUpInside)
        prevLabel.font = UIFont.systemFont(ofSize: 14)
        prevLabel.textColor = Theme.sub
        prevLabel.textAlignment = .center
        let tb = UIToolbar()
        tb.barStyle = .black
        tb.sizeToFit()
        tb.items = [UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil),
                    UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(dismissKb))]
        for f in [weightField, repsField] {
            f.textAlignment = .center
            f.textColor = .white
            f.backgroundColor = Theme.field
            f.layer.cornerRadius = 6
            f.font = UIFont.boldSystemFont(ofSize: 16)
            f.inputAccessoryView = tb
            f.keyboardAppearance = .dark
        }
        weightField.keyboardType = .decimalPad
        repsField.keyboardType = .numberPad
        weightField.addTarget(self, action: #selector(weightChanged), for: .editingChanged)
        repsField.addTarget(self, action: #selector(repsChanged), for: .editingChanged)
        doneBtn.setTitle("✓", for: .normal)
        doneBtn.titleLabel?.font = UIFont.boldSystemFont(ofSize: 20)
        doneBtn.layer.cornerRadius = 6
        doneBtn.addTarget(self, action: #selector(doneTapped), for: .touchUpInside)
        let subs: [UIView] = [typeBtn, prevLabel, weightField, repsField, doneBtn]
        for v in subs { contentView.addSubview(v) }
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        let c = SetCell.columns(contentView.bounds.width)
        typeBtn.frame = c[0]; prevLabel.frame = c[1]; weightField.frame = c[2]; repsField.frame = c[3]; doneBtn.frame = c[4]
    }

    func configure(label: String, labelColor: UIColor, prev: String, weight: String, reps: String,
                   weightPH: String, repsPH: String, done: Bool) {
        typeBtn.setTitle(label, for: .normal)
        typeBtn.setTitleColor(labelColor, for: .normal)
        prevLabel.text = prev
        weightField.text = weight
        repsField.text = reps
        weightField.placeholder = weightPH
        repsField.placeholder = repsPH
        doneBtn.backgroundColor = done ? Theme.green : Theme.field
        doneBtn.setTitleColor(done ? .white : Theme.sub, for: .normal)
        backgroundColor = done ? Theme.doneRow : Theme.card
    }

    @objc private func typeTapped() { onType?() }
    @objc private func doneTapped() { onDone?() }
    @objc private func weightChanged() { onWeight?(weightField.text ?? "") }
    @objc private func repsChanged() { onReps?(repsField.text ?? "") }
    @objc private func dismissKb() { endEditing(true) }
}

final class ActiveWorkoutVC: UITableViewController {
    var workout: Workout
    private var timer: Timer?
    private var previous: [String: [WorkoutSet]] = [:]
    private let nameLabel = UILabel()

    init(workout: Workout) {
        self.workout = workout
        super.init(style: .grouped)
    }
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        Theme.style(tableView)
        tableView.keyboardDismissMode = .interactive
        tableView.register(SetCell.self, forCellReuseIdentifier: "set")
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "add")
        tableView.sectionFooterHeight = 8

        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "•••", style: .plain, target: self, action: #selector(menu))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Finish", style: .done, target: self, action: #selector(finishTapped))

        let head = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 44))
        nameLabel.frame = CGRect(x: 16, y: 6, width: 288, height: 32)
        nameLabel.autoresizingMask = .flexibleWidth
        nameLabel.font = UIFont.boldSystemFont(ofSize: 22)
        nameLabel.textColor = .white
        head.addSubview(nameLabel)
        tableView.tableHeaderView = head

        let foot = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 180))
        let add = UIButton(type: .system)
        add.frame = CGRect(x: 16, y: 16, width: 288, height: 44)
        add.autoresizingMask = .flexibleWidth
        add.setTitle("Add Exercise", for: .normal)
        add.titleLabel?.font = UIFont.boldSystemFont(ofSize: 17)
        add.backgroundColor = Theme.accent
        add.setTitleColor(.white, for: .normal)
        add.layer.cornerRadius = 10
        add.addTarget(self, action: #selector(addExercise), for: .touchUpInside)
        let cancel = UIButton(type: .system)
        cancel.frame = CGRect(x: 16, y: 70, width: 288, height: 44)
        cancel.autoresizingMask = .flexibleWidth
        cancel.setTitle("Cancel Workout", for: .normal)
        cancel.setTitleColor(Theme.red, for: .normal)
        cancel.backgroundColor = Theme.card
        cancel.layer.cornerRadius = 10
        cancel.addTarget(self, action: #selector(discard), for: .touchUpInside)
        foot.addSubview(add)
        foot.addSubview(cancel)
        tableView.tableFooterView = foot

        nameLabel.text = workout.name
        rebuildPrevious()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tick()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        title = Fmt.hms(max(0, Int(Date().timeIntervalSince(workout.start))))
        let r = RestTimer.shared
        if r.endDate != nil {
            if r.remaining > 0 {
                navigationItem.prompt = "Rest  " + Fmt.clock(r.remaining)
            } else {
                r.finish()
                navigationItem.prompt = nil
                AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
            }
        } else if navigationItem.prompt != nil {
            navigationItem.prompt = nil
        }
    }

    private func persist() { Store.shared.mutate { $0.active = self.workout } }

    private func rebuildPrevious() {
        for e in workout.exercises where previous[e.exerciseID] == nil {
            previous[e.exerciseID] = Store.shared.previousSets(e.exerciseID, excluding: workout.id)
        }
    }

    private func locate(_ eid: String, _ sid: String) -> (Int, Int)? {
        guard let e = workout.exercises.firstIndex(where: { $0.id == eid }),
              let s = workout.exercises[e].sets.firstIndex(where: { $0.id == sid }) else { return nil }
        return (e, s)
    }

    private func update(_ eid: String, _ sid: String, _ f: (inout WorkoutSet) -> Void) {
        guard let (e, s) = locate(eid, sid) else { return }
        f(&workout.exercises[e].sets[s])
        persist()
    }

    private func mutateExercise(_ eid: String, _ f: (inout WorkoutExercise) -> Void) {
        guard let i = workout.exercises.firstIndex(where: { $0.id == eid }) else { return }
        f(&workout.exercises[i])
        persist()
    }

    // MARK: Table

    override func numberOfSections(in tableView: UITableView) -> Int { workout.exercises.count }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        workout.exercises[section].sets.count + 1
    }

    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat { 44 }
    override func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat { 70 }

    override func tableView(_ tableView: UITableView, heightForFooterInSection section: Int) -> CGFloat {
        workout.exercises[section].note.isEmpty ? 8 : 30
    }

    override func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {
        let note = workout.exercises[section].note
        if note.isEmpty { return nil }
        let v = UIView()
        let l = UILabel(frame: CGRect(x: 16, y: 4, width: tableView.bounds.width - 32, height: 22))
        l.font = UIFont.italicSystemFont(ofSize: 13)
        l.textColor = Theme.sub
        l.text = "Note: " + note
        v.addSubview(l)
        return v
    }

    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let ex = workout.exercises[section]
        let w = tableView.bounds.width
        let v = UIView(frame: CGRect(x: 0, y: 0, width: w, height: 70))
        v.backgroundColor = Theme.bg
        let name = UILabel(frame: CGRect(x: 16, y: 6, width: w - 76, height: 28))
        name.text = Store.shared.name(ex.exerciseID)
        name.font = UIFont.boldSystemFont(ofSize: 17)
        name.textColor = Theme.accent
        v.addSubview(name)
        let b = UIButton(type: .system)
        b.frame = CGRect(x: w - 60, y: 4, width: 50, height: 32)
        b.setTitle("•••", for: .normal)
        b.tag = section
        b.addTarget(self, action: #selector(exerciseMenu(_:)), for: .touchUpInside)
        v.addSubview(b)
        let cols = SetCell.columns(w)
        let caps = ["SET", "PREVIOUS", Fmt.unit.uppercased(), "REPS", "✓"]
        for i in 0..<5 {
            let l = UILabel(frame: CGRect(x: cols[i].minX, y: 44, width: cols[i].width, height: 18))
            l.text = caps[i]
            l.font = UIFont.boldSystemFont(ofSize: 11)
            l.textColor = Theme.sub
            l.textAlignment = .center
            v.addSubview(l)
        }
        return v
    }

    private func label(_ ex: WorkoutExercise, _ i: Int) -> (String, UIColor) {
        let t = ex.sets[i].type
        switch t {
        case .normal: return (String(ex.sets[0...i].filter { $0.type == .normal }.count), .white)
        case .warmup: return ("W", Theme.orange)
        case .drop: return ("D", Theme.purple)
        case .failure: return ("F", Theme.red)
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let ex = workout.exercises[indexPath.section]
        if indexPath.row == ex.sets.count {
            let c = tableView.dequeueReusableCell(withIdentifier: "add", for: indexPath)
            Theme.style(c)
            c.textLabel?.text = "+ Add Set"
            c.textLabel?.textAlignment = .center
            c.textLabel?.textColor = Theme.accent
            c.selectionStyle = .default
            return c
        }
        let c = tableView.dequeueReusableCell(withIdentifier: "set", for: indexPath) as! SetCell
        let i = indexPath.row
        let s = ex.sets[i]
        let prevSets = previous[ex.exerciseID] ?? []
        let p: WorkoutSet? = i < prevSets.count ? prevSets[i] : nil
        let fallback: WorkoutSet? = i > 0 ? ex.sets[i - 1] : nil
        let phW = p?.weight ?? fallback?.weight ?? 0
        let phR = p?.reps ?? fallback?.reps ?? 0
        let (lbl, col) = label(ex, i)
        c.configure(label: lbl, labelColor: col,
                    prev: p.map { Fmt.weight($0.weight) + "×" + String($0.reps) } ?? "—",
                    weight: s.weight > 0 ? Fmt.weight(s.weight) : "",
                    reps: s.reps > 0 ? String(s.reps) : "",
                    weightPH: phW > 0 ? Fmt.weight(phW) : "0",
                    repsPH: phR > 0 ? String(phR) : "0",
                    done: s.done)
        let eid = ex.id, sid = s.id
        c.onWeight = { [weak self] t in self?.update(eid, sid) { $0.weight = Fmt.parse(t) } }
        c.onReps = { [weak self] t in self?.update(eid, sid) { $0.reps = Int(t) ?? 0 } }
        c.onDone = { [weak self] in self?.toggleDone(eid, sid) }
        c.onType = { [weak self] in self?.chooseType(eid, sid) }
        return c
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let ex = workout.exercises[indexPath.section]
        if indexPath.row == ex.sets.count {
            view.endEditing(true)
            workout.exercises[indexPath.section].sets.append(WorkoutSet())
            persist()
            tableView.reloadSections(IndexSet(integer: indexPath.section), with: .none)
        }
    }

    private func toggleDone(_ eid: String, _ sid: String) {
        view.endEditing(true)
        guard let (e, s) = locate(eid, sid) else { return }
        var set = workout.exercises[e].sets[s]
        set.done = !set.done
        if set.done {
            let prevSets = previous[workout.exercises[e].exerciseID] ?? []
            let p: WorkoutSet? = s < prevSets.count ? prevSets[s] : nil
            let fb: WorkoutSet? = s > 0 ? workout.exercises[e].sets[s - 1] : nil
            if set.weight == 0 { set.weight = p?.weight ?? fb?.weight ?? 0 }
            if set.reps == 0 { set.reps = p?.reps ?? fb?.reps ?? 0 }
            RestTimer.shared.start(workout.exercises[e].rest)
        }
        workout.exercises[e].sets[s] = set
        persist()
        tableView.reloadRows(at: [IndexPath(row: s, section: e)], with: .none)
        tick()
    }

    private func chooseType(_ eid: String, _ sid: String) {
        var acts: [(String, UIAlertAction.Style, () -> Void)] = []
        for t in SetType.allCases {
            acts.append((t.title, .default, { [weak self] in
                self?.update(eid, sid) { $0.type = t }
                self?.tableView.reloadData()
            }))
        }
        acts.append(("Delete Set", .destructive, { [weak self] in
            guard let self = self, let (e, s) = self.locate(eid, sid) else { return }
            self.workout.exercises[e].sets.remove(at: s)
            self.persist()
            self.tableView.reloadData()
        }))
        sheet("Set Type", acts)
    }

    // MARK: Actions

    @objc private func addExercise() {
        view.endEditing(true)
        let pick = ExerciseListVC()
        pick.pickHandler = { [weak self] exs in
            guard let self = self else { return }
            for x in exs {
                self.workout.exercises.append(WorkoutExercise(exerciseID: x.id, sets: [WorkoutSet()], rest: Store.shared.db.defaultRest))
            }
            self.persist()
            self.rebuildPrevious()
            self.tableView.reloadData()
        }
        present(UINavigationController(rootViewController: pick), animated: true)
    }

    @objc private func exerciseMenu(_ b: UIButton) {
        let i = b.tag
        guard i < workout.exercises.count else { return }
        let ex = workout.exercises[i]
        let restTitle = "Rest Timer: " + (ex.rest == 0 ? "Off" : Fmt.clock(ex.rest))
        sheet(Store.shared.name(ex.exerciseID), [
            ("History & Records", .default, { [weak self] in
                if let e = Store.shared.exercise(ex.exerciseID) {
                    self?.navigationController?.pushViewController(ExerciseDetailVC(exercise: e), animated: true)
                }
            }),
            ("Note", .default, { [weak self] in self?.editNote(ex.id) }),
            (restTitle, .default, { [weak self] in self?.pickRest(ex.id) }),
            ("Remove Exercise", .destructive, { [weak self] in
                guard let self = self else { return }
                self.workout.exercises.removeAll { $0.id == ex.id }
                self.persist()
                self.tableView.reloadData()
            })
        ], source: b)
    }

    private func editNote(_ eid: String) {
        let cur = workout.exercises.first { $0.id == eid }?.note ?? ""
        prompt("Exercise Note", text: cur, placeholder: "Note") { [weak self] t in
            self?.mutateExercise(eid) { $0.note = t }
            self?.tableView.reloadData()
        }
    }

    private func pickRest(_ eid: String) {
        let opts: [(String, Int)] = [("Off", 0), ("0:30", 30), ("1:00", 60), ("1:30", 90), ("2:00", 120), ("3:00", 180), ("4:00", 240), ("5:00", 300)]
        var acts: [(String, UIAlertAction.Style, () -> Void)] = []
        for (t, s) in opts {
            acts.append((t, .default, { [weak self] in self?.mutateExercise(eid) { $0.rest = s } }))
        }
        sheet("Rest Timer", acts)
    }

    @objc private func menu() {
        view.endEditing(true)
        sheet(nil, [
            ("Rename Workout", .default, { [weak self] in
                guard let self = self else { return }
                self.prompt("Workout Name", text: self.workout.name) { t in
                    if t.isEmpty { return }
                    self.workout.name = t
                    self.nameLabel.text = t
                    self.persist()
                }
            }),
            ("Skip Rest Timer", .default, { RestTimer.shared.cancel() }),
            ("Save as Template", .default, { [weak self] in self?.saveTemplate() }),
            ("Minimize", .default, { [weak self] in self?.dismiss(animated: true) }),
            ("Discard Workout", .destructive, { [weak self] in self?.discard() })
        ])
    }

    private func saveTemplate() {
        prompt("Template Name", text: workout.name) { [weak self] t in
            guard let self = self, !t.isEmpty else { return }
            let tpl = Template(name: t, exercises: Store.shared.freshCopy(self.workout.exercises))
            Store.shared.mutate { $0.templates.append(tpl) }
            self.alert("Template Saved")
        }
    }

    @objc private func discard() {
        confirm("Discard Workout?", "All progress in this workout will be lost.", "Discard", destructive: true) { [weak self] in
            Store.shared.mutate { $0.active = nil }
            RestTimer.shared.cancel()
            self?.dismiss(animated: true)
        }
    }

    @objc private func finishTapped() {
        view.endEditing(true)
        var total = 0, done = 0
        for e in workout.exercises { for s in e.sets { total += 1; if s.done { done += 1 } } }
        if done == 0 {
            confirm("No Completed Sets", "Tick the ✓ on sets you've finished, or discard this workout.", "Discard", destructive: true) { [weak self] in
                Store.shared.mutate { $0.active = nil }
                RestTimer.shared.cancel()
                self?.dismiss(animated: true)
            }
            return
        }
        let msg: String? = done < total ? "Sets that aren't completed will be removed." : nil
        confirm("Finish Workout?", msg, "Finish") { [weak self] in self?.finish() }
    }

    private func finish() {
        var w = workout
        w.end = Date()
        var kept: [WorkoutExercise] = []
        for var e in w.exercises {
            e.sets = e.sets.filter { $0.done }
            if !e.sets.isEmpty { kept.append(e) }
        }
        w.exercises = kept
        Store.shared.mutate { $0.workouts.append(w); $0.active = nil }
        RestTimer.shared.cancel()
        dismiss(animated: true)
    }
}
