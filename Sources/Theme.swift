import UIKit

enum Theme {
    static let bg = UIColor(white: 0.06, alpha: 1)
    static let card = UIColor(white: 0.12, alpha: 1)
    static let field = UIColor(white: 0.22, alpha: 1)
    static let accent = UIColor(red: 0.25, green: 0.55, blue: 1.0, alpha: 1)
    static let green = UIColor(red: 0.20, green: 0.78, blue: 0.35, alpha: 1)
    static let doneRow = UIColor(red: 0.08, green: 0.26, blue: 0.13, alpha: 1)
    static let red = UIColor(red: 1.0, green: 0.27, blue: 0.23, alpha: 1)
    static let orange = UIColor(red: 1.0, green: 0.62, blue: 0.1, alpha: 1)
    static let purple = UIColor(red: 0.69, green: 0.45, blue: 1.0, alpha: 1)
    static let sub = UIColor(white: 0.62, alpha: 1)

    static func apply() {
        let nav = UINavigationBar.appearance()
        nav.barStyle = .black
        nav.isTranslucent = false
        nav.barTintColor = bg
        nav.tintColor = accent
        nav.titleTextAttributes = [.foregroundColor: UIColor.white]
        let tab = UITabBar.appearance()
        tab.barStyle = .black
        tab.isTranslucent = false
        tab.barTintColor = bg
        tab.tintColor = accent
        tab.unselectedItemTintColor = sub
    }

    static func style(_ tv: UITableView) {
        tv.backgroundColor = bg
        tv.separatorColor = UIColor(white: 0.2, alpha: 1)
        tv.tableFooterView = UIView(frame: CGRect(x: 0, y: 0, width: 1, height: 12))
    }

    static func style(_ c: UITableViewCell) {
        c.backgroundColor = card
        c.textLabel?.textColor = .white
        c.detailTextLabel?.textColor = sub
        c.tintColor = accent
        let sel = UIView(); sel.backgroundColor = UIColor(white: 0.2, alpha: 1)
        c.selectedBackgroundView = sel
    }
}

enum Fmt {
    static let lb = 2.20462262
    static var unit: String { Store.shared.db.useLbs ? "lb" : "kg" }

    static func disp(_ kg: Double) -> Double { Store.shared.db.useLbs ? kg * lb : kg }

    static func weight(_ kg: Double) -> String {
        let r = (disp(kg) * 10).rounded() / 10
        return r == r.rounded() ? String(Int(r)) : String(format: "%.1f", r)
    }

    static func parse(_ s: String) -> Double {
        let v = Double(s.replacingOccurrences(of: ",", with: ".")) ?? 0
        return Store.shared.db.useLbs ? v / lb : v
    }

    static func volume(_ kg: Double) -> String {
        let n = NumberFormatter(); n.numberStyle = .decimal; n.maximumFractionDigits = 0
        return (n.string(from: NSNumber(value: disp(kg).rounded())) ?? "0") + " " + unit
    }

    static func setLine(_ s: WorkoutSet) -> String {
        let t = s.type == .normal ? "" : "[" + s.type.tag + "] "
        return t + weight(s.weight) + " " + unit + " × " + String(s.reps)
    }

    static func duration(_ t: TimeInterval) -> String {
        let m = Int(t / 60)
        return m >= 60 ? "\(m / 60)h \(m % 60)m" : "\(m)m"
    }

    static func clock(_ s: Int) -> String { String(format: "%d:%02d", s / 60, s % 60) }

    static func hms(_ s: Int) -> String {
        s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60) : clock(s)
    }

    static let dateFmt: DateFormatter = {
        let f = DateFormatter(); f.dateStyle = .medium; f.timeStyle = .short; return f
    }()
    static let shortFmt: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "MMM d"; return f
    }()
    static let csvFmt: DateFormatter = {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm:ss"; f.locale = Locale(identifier: "en_US_POSIX"); return f
    }()
}

enum Icon {
    static func make(_ n: String) -> UIImage {
        let r = UIGraphicsImageRenderer(size: CGSize(width: 26, height: 26))
        let img = r.image { _ in
            UIColor.black.setStroke()
            let p = UIBezierPath()
            p.lineWidth = 2
            p.lineCapStyle = .round
            switch n {
            case "Profile":
                p.append(UIBezierPath(ovalIn: CGRect(x: 9, y: 3, width: 8, height: 8)))
                p.append(UIBezierPath(arcCenter: CGPoint(x: 13, y: 24), radius: 9, startAngle: .pi, endAngle: 0, clockwise: true))
            case "History":
                p.append(UIBezierPath(ovalIn: CGRect(x: 3, y: 3, width: 20, height: 20)))
                p.move(to: CGPoint(x: 13, y: 7)); p.addLine(to: CGPoint(x: 13, y: 13)); p.addLine(to: CGPoint(x: 17, y: 15))
            case "Workout":
                p.move(to: CGPoint(x: 3, y: 13)); p.addLine(to: CGPoint(x: 23, y: 13))
                p.move(to: CGPoint(x: 7, y: 6)); p.addLine(to: CGPoint(x: 7, y: 20))
                p.move(to: CGPoint(x: 19, y: 6)); p.addLine(to: CGPoint(x: 19, y: 20))
            default:
                for y in [7, 13, 19] as [CGFloat] { p.move(to: CGPoint(x: 5, y: y)); p.addLine(to: CGPoint(x: 21, y: y)) }
            }
            p.stroke()
        }
        return img.withRenderingMode(.alwaysTemplate)
    }
}

extension UIViewController {
    func sheet(_ title: String?, _ actions: [(String, UIAlertAction.Style, () -> Void)], source: UIView? = nil) {
        let a = UIAlertController(title: title, message: nil, preferredStyle: .actionSheet)
        for (t, s, f) in actions { a.addAction(UIAlertAction(title: t, style: s) { _ in f() }) }
        a.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        if let p = a.popoverPresentationController {
            let v: UIView = source ?? self.view
            p.sourceView = v
            p.sourceRect = v.bounds
        }
        DispatchQueue.main.async { self.present(a, animated: true) }
    }

    func choose(_ title: String, _ options: [String], _ done: @escaping (String) -> Void) {
        var acts: [(String, UIAlertAction.Style, () -> Void)] = []
        for o in options { acts.append((o, .default, { done(o) })) }
        sheet(title, acts)
    }

    func alert(_ title: String, _ msg: String? = nil) {
        let a = UIAlertController(title: title, message: msg, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default))
        DispatchQueue.main.async { self.present(a, animated: true) }
    }

    func confirm(_ title: String, _ msg: String?, _ ok: String, destructive: Bool = false, _ go: @escaping () -> Void) {
        let a = UIAlertController(title: title, message: msg, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        a.addAction(UIAlertAction(title: ok, style: destructive ? .destructive : .default) { _ in go() })
        DispatchQueue.main.async { self.present(a, animated: true) }
    }

    func prompt(_ title: String, text: String = "", placeholder: String = "", ok: String = "Save", _ done: @escaping (String) -> Void) {
        let a = UIAlertController(title: title, message: nil, preferredStyle: .alert)
        a.addTextField { tf in
            tf.text = text
            tf.placeholder = placeholder
            tf.autocapitalizationType = .words
        }
        a.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        a.addAction(UIAlertAction(title: ok, style: .default) { _ in
            let t = (a.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            done(t)
        })
        DispatchQueue.main.async { self.present(a, animated: true) }
    }

    func launch(_ w: Workout) {
        if Store.shared.db.active != nil {
            alert("Workout In Progress", "Finish or discard your current workout first.")
            return
        }
        Store.shared.mutate { $0.active = w }
        resumeActive()
    }

    func resumeActive() {
        guard let w = Store.shared.db.active else { return }
        let nav = UINavigationController(rootViewController: ActiveWorkoutVC(workout: w))
        present(nav, animated: true)
    }
}
