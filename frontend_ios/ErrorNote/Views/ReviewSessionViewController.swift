import UIKit
import Combine

/**
 * 错题复习页面
 * 对应 Web 端 pages/ReviewSession.tsx
 */
final class ReviewSessionViewController: UIViewController {
    let appVM: AppViewModel
    let reviewVM = ReviewViewModel()

    private var cancellables = Set<AnyCancellable>()
    private var loadTask: Task<Void, Never>?

    private let emptyLabel: UILabel = {
        let l = UILabel()
        l.textAlignment = .center
        l.textColor = .secondaryLabel
        l.numberOfLines = 0
        return l
    }()

    private let spinner = UIActivityIndicatorView(style: .large)
    private let contentStack = UIStackView()
    private let tipLabel = UILabel()
    private let segment = UISegmentedControl(items: ["个人错题", "公共错题"])
    private let adminTag = TagLabel(text: "公共错题复习", color: .systemPurple)
    private let filterHint = UILabel()
    private let progressTag = TagLabel(text: "1 / 1")
    private let timerLabel = UILabel()
    private let answerToggle = UIButton(type: .system)
    private let progressView = UIProgressView(progressViewStyle: .default)
    private let scrollView = UIScrollView()
    private let questionHtml = HtmlContentWebView()
    private let noteBox = UILabel()
    private let answerHtml = HtmlContentWebView()
    private let answerPlaceholder = UILabel()
    private let prevButton = UIButton(type: .system)
    private let nextButton = UIButton(type: .system)

    init(appVM: AppViewModel) {
        self.appVM = appVM
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "错题复习"
        view.backgroundColor = .systemBackground
        navigationItem.rightBarButtonItems = [
            UIBarButtonItem(image: UIImage(systemName: "doc.richtext"), style: .plain, target: self, action: #selector(tapExport)),
            UIBarButtonItem(image: UIImage(systemName: "arrow.clockwise"), style: .plain, target: self, action: #selector(tapReload)),
        ]
        setupUI()
        bind()
        scheduleLoad()
    }

    private func setupUI() {
        tipLabel.text = "换题后计时自动归零"
        tipLabel.font = .preferredFont(forTextStyle: .caption1)
        tipLabel.textColor = .secondaryLabel
        tipLabel.textAlignment = .center

        segment.addTarget(self, action: #selector(sourceChanged), for: .valueChanged)
        segment.selectedSegmentIndex = 0

        filterHint.font = .preferredFont(forTextStyle: .caption1)
        filterHint.numberOfLines = 0
        filterHint.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.08)
        filterHint.textAlignment = .center

        timerLabel.font = .monospacedDigitSystemFont(ofSize: 18, weight: .regular)
        timerLabel.textColor = .systemBlue
        var answerConfig = UIButton.Configuration.borderedProminent()
        answerConfig.title = "显示答案"
        answerToggle.configuration = answerConfig
        answerToggle.addTarget(self, action: #selector(tapToggleAnswer), for: .touchUpInside)

        let topRow = UIStackView(arrangedSubviews: [progressTag, UIView(), timerLabel, answerToggle])
        topRow.axis = .horizontal
        topRow.spacing = 8
        topRow.alignment = .center

        noteBox.numberOfLines = 0
        noteBox.font = .preferredFont(forTextStyle: .subheadline)
        noteBox.backgroundColor = UIColor.systemYellow.withAlphaComponent(0.15)
        noteBox.isHidden = true

        answerPlaceholder.text = "点击「显示答案」查看"
        answerPlaceholder.textColor = .secondaryLabel
        answerPlaceholder.textAlignment = .center

        let questionSection = makeSection(title: "题目", views: [questionHtml, noteBox])
        let answerSection = makeSection(title: "答案与解析", views: [answerHtml, answerPlaceholder])

        let inner = UIStackView(arrangedSubviews: [questionSection, answerSection])
        inner.axis = .vertical
        inner.spacing = 12
        inner.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(inner)
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        prevButton.setTitle("‹ 上一题", for: .normal)
        nextButton.setTitle("下一题 ›", for: .normal)
        prevButton.addTarget(self, action: #selector(tapPrev), for: .touchUpInside)
        nextButton.addTarget(self, action: #selector(tapNext), for: .touchUpInside)
        let navRow = UIStackView(arrangedSubviews: [prevButton, UIView(), nextButton])
        navRow.axis = .horizontal

        contentStack.axis = .vertical
        contentStack.spacing = 10
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        [tipLabel, segment, adminTag, filterHint, topRow, progressView, scrollView, navRow].forEach {
            contentStack.addArrangedSubview($0)
        }

        view.addSubview(contentStack)
        view.addSubview(spinner)
        view.addSubview(emptyLabel)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true

        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            contentStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            contentStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            contentStack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
            inner.topAnchor.constraint(equalTo: scrollView.topAnchor),
            inner.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            inner.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            inner.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            inner.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            emptyLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
        ])
    }

    private func makeSection(title: String, views: [UIView]) -> UIView {
        let caption = UILabel()
        caption.text = title
        caption.font = .preferredFont(forTextStyle: .caption1)
        caption.textColor = .secondaryLabel
        let stack = UIStackView(arrangedSubviews: [caption] + views)
        stack.axis = .vertical
        stack.spacing = 8
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        stack.backgroundColor = .secondarySystemBackground
        stack.layer.cornerRadius = 10
        return stack
    }

    private func bind() {
        Publishers.MergeMany(
            appVM.$sessionKey.map { _ in () }.eraseToAnyPublisher(),
            appVM.$selectedSubject.map { _ in () }.eraseToAnyPublisher(),
            appVM.$selectedQuestionType.map { _ in () }.eraseToAnyPublisher(),
            reviewVM.$source.map { _ in () }.eraseToAnyPublisher()
        )
        .debounce(for: .milliseconds(50), scheduler: DispatchQueue.main)
        .sink { [weak self] in self?.scheduleLoad() }
        .store(in: &cancellables)

        Publishers.CombineLatest4(
            reviewVM.$loading,
            reviewVM.$currentIndex,
            reviewVM.$showAnswer,
            reviewVM.$elapsedSeconds
        )
        .combineLatest(reviewVM.$privateQuestions, reviewVM.$publicQuestions, appVM.$selectedSubject)
        .receive(on: DispatchQueue.main)
        .sink { [weak self] _ in self?.render() }
        .store(in: &cancellables)
    }

    private func render() {
        if appVM.selectedSubject == nil {
            contentStack.isHidden = true
            spinner.stopAnimating()
            emptyLabel.isHidden = false
            emptyLabel.text = "请先选择科目"
            return
        }

        if reviewVM.loading {
            contentStack.isHidden = true
            emptyLabel.isHidden = true
            spinner.startAnimating()
            return
        }

        spinner.stopAnimating()
        if reviewVM.questionCount == 0 {
            contentStack.isHidden = true
            emptyLabel.isHidden = false
            emptyLabel.text = "暂无错题"
            return
        }

        emptyLabel.isHidden = true
        contentStack.isHidden = false
        segment.isHidden = appVM.isAdmin
        adminTag.isHidden = !appVM.isAdmin

        var hint = "当前筛选：科目 ID \(appVM.selectedSubject ?? 0)"
        if let qt = appVM.selectedQuestionType, qt > 0 { hint += " · 题型 ID \(qt)" }
        else { hint += " · 全部题型" }
        filterHint.text = "  \(hint)  "

        progressTag.text = "\(reviewVM.currentIndex + 1) / \(reviewVM.questionCount)"
        timerLabel.text = "⏱ \(formatElapsed(reviewVM.elapsedSeconds))"
        var answerConfig = answerToggle.configuration ?? .borderedProminent()
        answerConfig.title = reviewVM.showAnswer ? "隐藏答案" : "显示答案"
        answerToggle.configuration = answerConfig
        progressView.progress = Float(reviewVM.currentIndex + 1) / Float(max(reviewVM.questionCount, 1))

        if let q = reviewVM.currentPrivate {
            questionHtml.load(content: q.title)
            if let note = q.personal_note {
                noteBox.isHidden = false
                noteBox.text = "笔记：\n\(note)"
            } else {
                noteBox.isHidden = true
            }
        } else if let q = reviewVM.currentPublic {
            questionHtml.load(content: q.title)
            noteBox.isHidden = true
        }

        if reviewVM.showAnswer {
            answerPlaceholder.isHidden = true
            answerHtml.isHidden = false
            let answer = reviewVM.currentPrivate?.answer ?? reviewVM.currentPublic?.answer
            let analysis = reviewVM.currentPrivate?.analysis ?? reviewVM.currentPublic?.analysis
            var html = "<p><b>答案</b></p>"
            html += answer.map { $0 } ?? "<p>（暂无答案）</p>"
            if let analysis {
                html += "<p><b>解析</b></p>\(analysis)"
            }
            answerHtml.load(content: html)
        } else {
            answerHtml.isHidden = true
            answerPlaceholder.isHidden = false
        }

        prevButton.isEnabled = reviewVM.currentIndex > 0
        nextButton.isEnabled = reviewVM.currentIndex < reviewVM.questionCount - 1
    }

    private func scheduleLoad() {
        loadTask?.cancel()
        loadTask = Task { await load() }
    }

    private func load() async {
        await reviewVM.loadQuestions(
            isAdmin: appVM.isAdmin,
            subjectId: appVM.selectedSubject,
            questionTypeId: appVM.selectedQuestionType
        )
    }

    @objc private func sourceChanged() {
        reviewVM.source = segment.selectedSegmentIndex == 0 ? .privateSource : .publicSource
    }
    @objc private func tapToggleAnswer() { reviewVM.toggleAnswer() }
    @objc private func tapPrev() { reviewVM.goPrev() }
    @objc private func tapNext() { reviewVM.goNext() }
    @objc private func tapReload() { scheduleLoad() }
    @objc private func tapExport() {
        present(UINavigationController(rootViewController: ExportPdfViewController(appVM: appVM)), animated: true)
    }
}
