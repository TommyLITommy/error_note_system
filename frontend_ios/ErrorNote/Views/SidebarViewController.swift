import UIKit
import Combine

/**
 * 侧栏：用户切换、科目、导航、题型筛选
 * 对应原 SwiftUI ContentView.sidebarContent
 */
final class SidebarViewController: UIViewController {
    let appVM: AppViewModel
    var onSelectTab: ((MainTab) -> Void)?

    private var cancellables = Set<AnyCancellable>()
    private var selectedTab: MainTab = .bank

    private enum Section: Int, CaseIterable {
        case user, subject, nav, types
    }

    private lazy var tableView: UITableView = {
        let tv = UITableView(frame: .zero, style: .insetGrouped)
        tv.translatesAutoresizingMaskIntoConstraints = false
        tv.dataSource = self
        tv.delegate = self
        tv.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        tv.register(UserSwitcherCell.self, forCellReuseIdentifier: UserSwitcherCell.reuseId)
        return tv
    }()

    init(appVM: AppViewModel) {
        self.appVM = appVM
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "错题管理系统"
        view.backgroundColor = .systemGroupedBackground
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        bind()
    }

    private func bind() {
        Publishers.MergeMany(
            appVM.$user.map { _ in () }.eraseToAnyPublisher(),
            appVM.$authLoading.map { _ in () }.eraseToAnyPublisher(),
            appVM.$subjects.map { _ in () }.eraseToAnyPublisher(),
            appVM.$questionTypes.map { _ in () }.eraseToAnyPublisher(),
            appVM.$typesLoading.map { _ in () }.eraseToAnyPublisher(),
            appVM.$selectedSubject.map { _ in () }.eraseToAnyPublisher(),
            appVM.$selectedQuestionType.map { _ in () }.eraseToAnyPublisher()
        )
        .receive(on: DispatchQueue.main)
        .sink { [weak self] in self?.tableView.reloadData() }
        .store(in: &cancellables)

        appVM.$toastMessage
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] toast in
                self?.presentAlert(message: toast) {
                    self?.appVM.toastMessage = nil
                }
            }
            .store(in: &cancellables)

        appVM.$typeCountVersion
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                guard let self, let sid = self.appVM.selectedSubject else { return }
                Task { await self.appVM.loadQuestionTypes(subjectId: sid) }
            }
            .store(in: &cancellables)
    }
}

extension SidebarViewController: UITableViewDataSource, UITableViewDelegate {
    func numberOfSections(in tableView: UITableView) -> Int { Section.allCases.count }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section) {
        case .subject: return "科目"
        case .nav: return "导航"
        case .types: return "题型筛选（基础只读 · 自定义仅本人）"
        default: return nil
        }
    }

    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        guard Section(rawValue: section) == .types else { return nil }
        return "点「新增自定义题型」创建；自定义项可左滑重命名/删除"
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section) {
        case .user: return 1
        case .subject: return max(appVM.subjects.count, 1)
        case .nav: return MainTab.allCases.count
        case .types:
            if appVM.typesLoading { return 1 }
            // 全部 + 题型列表 + 新增按钮行
            return 2 + appVM.questionTypes.count
        default: return 0
        }
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch Section(rawValue: indexPath.section) {
        case .user:
            let cell = tableView.dequeueReusableCell(withIdentifier: UserSwitcherCell.reuseId, for: indexPath) as! UserSwitcherCell
            cell.switcher.configure(user: appVM.user, loading: appVM.authLoading)
            cell.switcher.onTokenChange = { [weak self] token in
                self?.appVM.switchToken(token)
            }
            cell.selectionStyle = .none
            return cell

        case .subject:
            let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
            var config = cell.defaultContentConfiguration()
            if appVM.subjects.isEmpty {
                config.text = "加载中…"
                cell.accessoryType = .none
            } else {
                let s = appVM.subjects[indexPath.row]
                config.text = "\(s.icon ?? "") \(s.name)"
                cell.accessoryType = appVM.selectedSubject == s.id ? .checkmark : .none
            }
            cell.contentConfiguration = config
            return cell

        case .nav:
            let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
            let tab = MainTab.allCases[indexPath.row]
            var config = cell.defaultContentConfiguration()
            config.text = tab.title
            config.image = UIImage(systemName: tab.systemImage)
            cell.contentConfiguration = config
            cell.accessoryType = selectedTab == tab ? .checkmark : .none
            return cell

        case .types:
            let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
            var config = cell.defaultContentConfiguration()
            if appVM.typesLoading {
                config.text = "加载中…"
                cell.accessoryType = .none
            } else if indexPath.row == 0 {
                config.text = "全部题型"
                let selected = appVM.selectedQuestionType == nil || appVM.selectedQuestionType == 0
                cell.accessoryType = selected ? .checkmark : .none
            } else if indexPath.row == appVM.questionTypes.count + 1 {
                config.text = "＋ 新增自定义题型"
                config.secondaryText = nil
                cell.accessoryType = .none
            } else {
                let qt = appVM.questionTypes[indexPath.row - 1]
                config.text = qt.isCustom ? "\(qt.name)（自定义）" : qt.name
                config.secondaryText = "\(qt.question_count ?? 0)"
                cell.accessoryType = appVM.selectedQuestionType == qt.id ? .checkmark : .none
            }
            cell.contentConfiguration = config
            return cell

        default:
            return UITableViewCell()
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        switch Section(rawValue: indexPath.section) {
        case .subject:
            guard !appVM.subjects.isEmpty else { return }
            appVM.onSubjectChange(appVM.subjects[indexPath.row].id)
        case .nav:
            let tab = MainTab.allCases[indexPath.row]
            selectedTab = tab
            tableView.reloadSections(IndexSet(integer: Section.nav.rawValue), with: .none)
            onSelectTab?(tab)
        case .types:
            guard !appVM.typesLoading else { return }
            if indexPath.row == 0 {
                appVM.onQuestionTypeChange(0)
            } else if indexPath.row == appVM.questionTypes.count + 1 {
                promptCreateType()
            } else {
                appVM.onQuestionTypeChange(appVM.questionTypes[indexPath.row - 1].id)
            }
            tableView.reloadSections(IndexSet(integer: Section.types.rawValue), with: .none)
        default:
            break
        }
    }

    func tableView(
        _ tableView: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        guard Section(rawValue: indexPath.section) == .types,
              !appVM.typesLoading,
              indexPath.row > 0,
              indexPath.row <= appVM.questionTypes.count else { return nil }
        let qt = appVM.questionTypes[indexPath.row - 1]
        guard qt.isCustom else { return nil }

        let rename = UIContextualAction(style: .normal, title: "重命名") { [weak self] _, _, done in
            self?.promptRenameType(qt)
            done(true)
        }
        rename.backgroundColor = .systemBlue

        let delete = UIContextualAction(style: .destructive, title: "删除") { [weak self] _, _, done in
            self?.confirmDeleteType(qt)
            done(true)
        }
        return UISwipeActionsConfiguration(actions: [delete, rename])
    }

    private func promptCreateType() {
        let alert = UIAlertController(title: "新增自定义题型", message: nil, preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "题型名称" }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "创建", style: .default) { [weak self] _ in
            let name = alert.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !name.isEmpty else { return }
            self?.appVM.createQuestionType(name: name)
        })
        present(alert, animated: true)
    }

    private func promptRenameType(_ qt: QuestionType) {
        let alert = UIAlertController(title: "重命名题型", message: nil, preferredStyle: .alert)
        alert.addTextField {
            $0.text = qt.name
            $0.placeholder = "新名称"
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "保存", style: .default) { [weak self] _ in
            let name = alert.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !name.isEmpty else { return }
            self?.appVM.renameQuestionType(typeId: qt.id, name: name)
        })
        present(alert, animated: true)
    }

    private func confirmDeleteType(_ qt: QuestionType) {
        let alert = UIAlertController(
            title: "删除自定义题型",
            message: "若仍有题目引用将无法删除",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "删除", style: .destructive) { [weak self] _ in
            self?.appVM.deleteQuestionType(typeId: qt.id)
        })
        present(alert, animated: true)
    }
}

final class UserSwitcherCell: UITableViewCell {
    static let reuseId = "UserSwitcherCell"
    let switcher = UserSwitcherView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        switcher.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(switcher)
        NSLayoutConstraint.activate([
            switcher.topAnchor.constraint(equalTo: contentView.topAnchor),
            switcher.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            switcher.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            switcher.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
