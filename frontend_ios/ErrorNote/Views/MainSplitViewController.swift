import UIKit

enum MainTab: Int, CaseIterable {
    case bank = 0
    case review = 1

    var title: String {
        switch self {
        case .bank: return "错题库"
        case .review: return "错题复习"
        }
    }

    var systemImage: String {
        switch self {
        case .bank: return "externaldrive"
        case .review: return "book"
        }
    }
}

/**
 * 主界面：侧栏 + Tab
 * 对应原 SwiftUI ContentView / NavigationSplitView
 */
final class MainSplitViewController: UISplitViewController {
    let appVM = AppViewModel()

    private lazy var sidebarVC = SidebarViewController(appVM: appVM)
    private lazy var bankVC = WrongQuestionBankViewController(appVM: appVM)
    private lazy var reviewVC = ReviewSessionViewController(appVM: appVM)
    private lazy var bankNav = UINavigationController(rootViewController: bankVC)
    private lazy var reviewNav = UINavigationController(rootViewController: reviewVC)
    private lazy var tabBar: UITabBarController = {
        let tab = UITabBarController()
        bankNav.tabBarItem = UITabBarItem(
            title: MainTab.bank.title,
            image: UIImage(systemName: MainTab.bank.systemImage),
            tag: 0
        )
        reviewNav.tabBarItem = UITabBarItem(
            title: MainTab.review.title,
            image: UIImage(systemName: MainTab.review.systemImage),
            tag: 1
        )
        tab.viewControllers = [bankNav, reviewNav]
        return tab
    }()

    init() {
        super.init(style: .doubleColumn)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        preferredDisplayMode = .oneBesideSecondary
        preferredSplitBehavior = .tile

        let sidebarNav = UINavigationController(rootViewController: sidebarVC)
        setViewController(sidebarNav, for: .primary)
        setViewController(tabBar, for: .secondary)

        sidebarVC.onSelectTab = { [weak self] tab in
            self?.selectTab(tab)
        }
        bankVC.onSwitchToReview = { [weak self] in
            self?.selectTab(.review)
        }

        // iPhone 紧凑宽度下可通过导航栏按钮打开侧栏
        bankVC.navigationItem.leftBarButtonItem = displayModeButtonItem
        reviewVC.navigationItem.leftBarButtonItem = displayModeButtonItem
        bankVC.navigationItem.leftItemsSupplementBackButton = true
        reviewVC.navigationItem.leftItemsSupplementBackButton = true
    }

    func selectTab(_ tab: MainTab) {
        tabBar.selectedIndex = tab.rawValue
        show(.secondary)
    }
}
