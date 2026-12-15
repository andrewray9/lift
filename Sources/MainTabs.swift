import UIKit

final class MainTabs: UITabBarController {
    override func viewDidLoad() {
        super.viewDidLoad()
        var navs: [UINavigationController] = []
        let items: [(UIViewController, String)] = [
            (ProfileVC(), "Profile"), (HistoryVC(), "History"), (StartVC(), "Workout"), (ExerciseListVC(), "Exercises")
        ]
        for (vc, t) in items {
            vc.title = t
            let n = UINavigationController(rootViewController: vc)
            n.tabBarItem = UITabBarItem(title: t, image: Icon.make(t), tag: 0)
            navs.append(n)
        }
        viewControllers = navs
        selectedIndex = 2
    }
}
