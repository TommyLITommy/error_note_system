import UIKit
import Combine

/**
 * 错题库主页面
 * 对应 Web 端 pages/WrongQuestionBank.tsx / 原 SwiftUI WrongQuestionBankView
 */
final class WrongQuestionBankViewController: UIViewController {
    let appVM: AppViewModel
    let bankVM = WrongBankViewModel()
    var onSwitchToReview: (() -> Void)?

    private var cancellables = Set<AnyCancellable>()
    private var reloadTask: Task<Void, Never>?

    private let titleLabel: UILabel = {
        let l = UILabel()
        l.font = .systemFont(ofSize: 22, weight: .bold)
        return l
    }()

    private let reviewButton = UIButton(type: .system)
    private let refreshButton = UIButton(type: .system)
    private let exportButton = UIButton(type: .system)
    private let addButton = UIButton(type: .system)
    private let segment = UISegmentedControl(items: ["我的私有错题", "全局公共错题"])
    private let hintLabel: UILabel = {
        let l = UILabel()
        l.font = .preferredFont(forTextStyle: .caption1)
        l.numberOfLines = 0
        l.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.08)
        l.textAlignment = .center
        return l
    }()

    private let spinner = UIActivityIndicatorView(style: .large)
    private let emptyLabel: UILabel = {
        let l = UILabel()
        l.textColor = .secondaryLabel
        l.textAlignment = .center
        return l
    }()

    private lazy var tableView: UITableView = {
        let tv = UITableView(frame: .zero, style: .plain)
        tv.translatesAutoresizingMaskIntoConstraints = false
        tv.dataSource = self
        tv.delegate = self
        tv.separatorStyle = .none
        tv.backgroundColor = .systemGroupedBackground
        tv.register(WrongQuestionCardCell.self, forCellReuseIdentifier: WrongQuestionCardCell.reuseId)
        tv.rowHeight = UITableView.automaticDimension
        tv.estimatedRowHeight = 180
        return tv
    }()

    private let prevButton = UIButton(type: .system)
    private let nextButton = UIButton(type: .system)
    private let pageLabel = UILabel()

    init(appVM: AppViewModel) {
        self.appVM = appVM
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        navigationItem.title = "错题库"
        setupUI()
        bind()
        scheduleReload()
    }

    private func setupUI() {
        reviewButton.setTitle("开始复习", for: .normal)
        refreshButton.setImage(UIImage(systemName: "arrow.clockwise"), for: .normal)
        exportButton.setImage(UIImage(systemName: "doc.richtext"), for: .normal)
        addButton.setImage(UIImage(systemName: "plus"), for: .normal)

        reviewButton.addTarget(self, action: #selector(tapReview), for: .touchUpInside)
        refreshButton.addTarget(self, action: #selector(tapRefresh), for: .touchUpInside)
        exportButton.addTarget(self, action: #selector(tapExport), for: .touchUpInside)
        addButton.addTarget(self, action: #selector(tapAdd), for: .touchUpInside)
        segment.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        segment.selectedSegmentIndex = 0

        prevButton.setTitle("上一页", for: .normal)
        nextButton.setTitle("下一页", for: .normal)
        prevButton.addTarget(self, action: #selector(tapPrev), for: .touchUpInside)
        nextButton.addTarget(self, action: #selector(tapNext), for: .touchUpInside)
        pageLabel.font = .preferredFont(forTextStyle: .subheadline)
        pageLabel.textAlignment = .center

        let topBar = UIStackView(arrangedSubviews: [titleLabel, UIView(), reviewButton, refreshButton, exportButton, addButton])
        topBar.axis = .horizontal
        topBar.spacing = 8
        topBar.alignment = .center

        let pageBar = UIStackView(arrangedSubviews: [prevButton, pageLabel, nextButton])
        pageBar.axis = .horizontal
        pageBar.distribution = .equalCentering

        let stack = UIStackView(arrangedSubviews: [topBar, segment, hintLabel, tableView, pageBar])
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        view.addSubview(spinner)
        view.addSubview(emptyLabel)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            hintLabel.heightAnchor.constraint(greaterThanOrEqualToConstant: 36),
        ])
    }

    private func bind() {
        Publishers.MergeMany(
            appVM.$sessionKey.map { _ in () }.eraseToAnyPublisher(),
            appVM.$selectedSubject.map { _ in () }.eraseToAnyPublisher(),
            appVM.$selectedQuestionType.map { _ in () }.eraseToAnyPublisher(),
            appVM.$user.map { _ in () }.eraseToAnyPublisher(),
            bankVM.$activeTab.map { _ in () }.eraseToAnyPublisher(),
            bankVM.$currentPage.map { _ in () }.eraseToAnyPublisher()
        )
        .debounce(for: .milliseconds(50), scheduler: DispatchQueue.main)
        .sink { [weak self] in self?.scheduleReload() }
        .store(in: &cancellables)

        Publishers.CombineLatest4(bankVM.$loading, bankVM.$privateWrongs, bankVM.$publicWrongs, bankVM.$message)
            .combineLatest(bankVM.$privateTabCount, bankVM.$publicTabCount, bankVM.$totalCount, bankVM.$currentPage)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.render() }
            .store(in: &cancellables)
    }

    private func render() {
        titleLabel.text = appVM.isAdmin ? "公共错题库" : "错题库中心"
        segment.isHidden = appVM.isAdmin
        addButton.isHidden = appVM.isAdmin
        segment.setTitle("我的私有错题 (\(bankVM.privateTabCount))", forSegmentAt: 0)
        segment.setTitle("全局公共错题 (\(bankVM.publicTabCount))", forSegmentAt: 1)
        hintLabel.text = "  \(alertMessage)  "

        if bankVM.loading {
            spinner.startAnimating()
            tableView.isHidden = true
            emptyLabel.isHidden = true
        } else {
            spinner.stopAnimating()
            let isPrivate = !appVM.isAdmin && bankVM.activeTab == .privateTab
            let isEmpty = isPrivate ? bankVM.privateWrongs.isEmpty : bankVM.publicWrongs.isEmpty
            emptyLabel.isHidden = !isEmpty
            tableView.isHidden = isEmpty
            emptyLabel.text = isPrivate ? "暂无个人错题" : "暂无公共错题"
            tableView.reloadData()
        }

        pageLabel.text = "第 \(bankVM.currentPage) 页 / 共 \(bankVM.totalCount) 条"
        prevButton.isEnabled = bankVM.currentPage > 1
        nextButton.isEnabled = bankVM.currentPage * bankVM.pageSize < bankVM.totalCount

        if let msg = bankVM.message {
            bankVM.message = nil
            presentAlert(message: msg)
        }
    }

    private var alertMessage: String {
        if appVM.isAdmin { return "管理员仅管理公共错题库" }
        if bankVM.activeTab == .privateTab { return "私有错题库为个人资产，可贡献到公共库" }
        return "访客无法删除公共错题；可使用「划归」加入个人库"
    }

    private var isShowingPrivate: Bool {
        !appVM.isAdmin && bankVM.activeTab == .privateTab
    }

    private func scheduleReload() {
        reloadTask?.cancel()
        reloadTask = Task { await reload() }
    }

    private func reload() async {
        let tab = appVM.isAdmin ? WrongBankViewModel.Tab.publicTab : bankVM.activeTab
        await bankVM.loadList(
            isAdmin: appVM.isAdmin,
            subjectId: appVM.selectedSubject,
            questionTypeId: appVM.selectedQuestionType,
            tab: tab,
            page: bankVM.currentPage
        )
        await bankVM.loadTabCounts(
            subjectId: appVM.selectedSubject,
            questionTypeId: appVM.selectedQuestionType,
            isAdmin: appVM.isAdmin
        )
        appVM.refreshTypeCounts()
    }

    @objc private func tapReview() { onSwitchToReview?() }
    @objc private func tapRefresh() { scheduleReload() }
    @objc private func tapExport() {
        let vc = ExportPdfViewController(appVM: appVM)
        present(UINavigationController(rootViewController: vc), animated: true)
    }
    @objc private func tapAdd() {
        let vc = AddQuestionViewController(appVM: appVM) { [weak self] in self?.scheduleReload() }
        present(UINavigationController(rootViewController: vc), animated: true)
    }
    @objc private func segmentChanged() {
        bankVM.activeTab = segment.selectedSegmentIndex == 0 ? .privateTab : .publicTab
        bankVM.currentPage = 1
    }
    @objc private func tapPrev() {
        if bankVM.currentPage > 1 { bankVM.currentPage -= 1 }
    }
    @objc private func tapNext() {
        if bankVM.currentPage * bankVM.pageSize < bankVM.totalCount { bankVM.currentPage += 1 }
    }

    private func showDetailPrivate(_ item: UserPrivateWrong, index: Int) {
        let vc = QuestionDetailViewController(
            titleText: item.title, answer: item.answer, analysis: item.analysis,
            difficulty: item.difficulty, subjectName: item.subject_name,
            typeName: item.question_type_name, questionId: item.question_id,
            displayIndex: index, personalNote: item.personal_note
        )
        present(UINavigationController(rootViewController: vc), animated: true)
    }

    private func showDetailPublic(_ item: PublicWrongBank, index: Int) {
        let vc = QuestionDetailViewController(
            titleText: item.title, answer: item.answer, analysis: item.analysis,
            difficulty: item.difficulty, subjectName: item.subject_name,
            typeName: item.question_type_name, questionId: item.question_id,
            displayIndex: index, personalNote: nil
        )
        present(UINavigationController(rootViewController: vc), animated: true)
    }
}

extension WrongQuestionBankViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        isShowingPrivate ? bankVM.privateWrongs.count : bankVM.publicWrongs.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: WrongQuestionCardCell.reuseId, for: indexPath) as! WrongQuestionCardCell
        let displayIndex = (bankVM.currentPage - 1) * bankVM.pageSize + indexPath.row + 1

        if isShowingPrivate {
            let item = bankVM.privateWrongs[indexPath.row]
            cell.configure(
                displayIndex: displayIndex,
                title: item.title,
                difficulty: item.difficulty,
                subjectName: item.subject_name,
                typeName: item.question_type_name,
                isPrivate: true,
                collectCount: nil,
                source: item.source,
                personalNote: item.personal_note,
                showDelete: item.user_id == appVM.user?.id,
                showContribute: true,
                showCollect: false,
                onViewDetail: { [weak self] in self?.showDetailPrivate(item, index: displayIndex) },
                onContribute: { [weak self] in
                    Task {
                        if await self?.bankVM.contribute(item.question_id) == true {
                            await self?.reload()
                        }
                    }
                },
                onCollect: {},
                onDelete: { [weak self] in
                    self?.presentConfirm(
                        title: "确认删除",
                        message: "删除后仅移除个人错题，不影响公共库"
                    ) {
                        Task {
                            if await self?.bankVM.deletePrivate(item.id) == true {
                                await self?.reload()
                            }
                        }
                    }
                }
            )
        } else {
            let item = bankVM.publicWrongs[indexPath.row]
            cell.configure(
                displayIndex: displayIndex,
                title: item.title,
                difficulty: item.difficulty,
                subjectName: item.subject_name,
                typeName: item.question_type_name,
                isPrivate: false,
                collectCount: item.total_collect_count,
                source: nil,
                personalNote: nil,
                showDelete: appVM.isAdmin,
                showContribute: false,
                showCollect: !appVM.isAdmin,
                onViewDetail: { [weak self] in self?.showDetailPublic(item, index: displayIndex) },
                onContribute: {},
                onCollect: { [weak self] in
                    Task {
                        if await self?.bankVM.collect(item.question_id) == true {
                            await self?.reload()
                        }
                    }
                },
                onDelete: { [weak self] in
                    self?.presentConfirm(
                        title: "确认删除",
                        message: "删除后仅从公共错题库移除"
                    ) {
                        Task {
                            if await self?.bankVM.deletePublic(item.id) == true {
                                await self?.reload()
                            }
                        }
                    }
                }
            )
        }
        return cell
    }
}
