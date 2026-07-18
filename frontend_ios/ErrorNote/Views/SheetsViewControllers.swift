import UIKit

/**
 * 题目详情
 * 对应原 SwiftUI QuestionDetailSheet
 */
final class QuestionDetailViewController: UIViewController {
    private let titleText: String
    private let answer: String?
    private let analysis: String?
    private let difficulty: Int
    private let subjectName: String?
    private let typeName: String?
    private let questionId: Int
    private let displayIndex: Int
    private let personalNote: String?

    init(
        titleText: String,
        answer: String?,
        analysis: String?,
        difficulty: Int,
        subjectName: String?,
        typeName: String?,
        questionId: Int,
        displayIndex: Int,
        personalNote: String?
    ) {
        self.titleText = titleText
        self.answer = answer
        self.analysis = analysis
        self.difficulty = difficulty
        self.subjectName = subjectName
        self.typeName = typeName
        self.questionId = questionId
        self.displayIndex = displayIndex
        self.personalNote = personalNote
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "题目详情"
        view.backgroundColor = .systemBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "关闭", style: .done, target: self, action: #selector(close))

        let tags = UIStackView(arrangedSubviews: [
            TagLabel(text: "第 \(displayIndex) 题"),
            TagLabel(text: "ID \(questionId)"),
            TagLabel(text: DifficultyConstants.labels[safe: difficulty] ?? "未知"),
        ])
        tags.axis = .horizontal
        tags.spacing = 6

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 10
        stack.addArrangedSubview(tags)
        stack.addArrangedSubview(section("题目", html: titleText))
        if let answer { stack.addArrangedSubview(section("答案", html: answer)) }
        if let analysis { stack.addArrangedSubview(section("解析", html: analysis)) }
        if let note = personalNote {
            let caption = UILabel()
            caption.text = "个人笔记"
            caption.font = .systemFont(ofSize: 12, weight: .bold)
            caption.textColor = .systemOrange
            let body = UILabel()
            body.text = note
            body.numberOfLines = 0
            stack.addArrangedSubview(caption)
            stack.addArrangedSubview(body)
        }

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        scroll.addSubview(stack)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            stack.topAnchor.constraint(equalTo: scroll.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: scroll.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: scroll.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: scroll.bottomAnchor, constant: -16),
            stack.widthAnchor.constraint(equalTo: scroll.widthAnchor, constant: -32),
        ])
    }

    private func section(_ name: String, html: String) -> UIView {
        let caption = UILabel()
        caption.text = name
        caption.font = .preferredFont(forTextStyle: .caption1)
        caption.textColor = .secondaryLabel
        let web = HtmlContentWebView()
        web.load(content: html)
        let s = UIStackView(arrangedSubviews: [caption, web])
        s.axis = .vertical
        s.spacing = 4
        return s
    }

    @objc private func close() { dismiss(animated: true) }
}

/**
 * 导入错题
 * 对应原 SwiftUI AddQuestionSheet
 */
final class AddQuestionViewController: UITableViewController {
    private let appVM: AppViewModel
    private let onSuccess: () -> Void

    private var tabIndex = 0
    private var subjectId: Int?
    private var typeId: Int?
    private var difficulty = 3
    private var questionTypes: [QuestionType] = []
    private var titleText = ""
    private var answer = ""
    private var analysis = ""
    private var personalNote = ""
    private var batchText = ""
    private var batchJson = ""
    private var loading = false
    private var errorMsg: String?
    private var successMsg: String?
    private var prefsLoaded = false

    init(appVM: AppViewModel, onSuccess: @escaping () -> Void) {
        self.appVM = appVM
        self.onSuccess = onSuccess
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "导入错题"
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "取消", style: .plain, target: self, action: #selector(close))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "保存", style: .done, target: self, action: #selector(save))
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        tableView.register(TextInputCell.self, forCellReuseIdentifier: TextInputCell.reuseId)
        loadPrefsIfNeeded()
    }

    private func loadPrefsIfNeeded() {
        guard !prefsLoaded else { return }
        prefsLoaded = true
        let saved = AddQuestionPrefStore.load()
        subjectId = saved.subjectId ?? appVM.selectedSubject ?? appVM.subjects.first?.id
        difficulty = saved.difficulty
        if let sid = subjectId {
            Task {
                questionTypes = (try? await ErrorNoteRepository.shared.getQuestionTypes(subjectId: sid)) ?? []
                if let tid = saved.questionTypeId, questionTypes.contains(where: { $0.id == tid }) {
                    typeId = tid
                }
                await MainActor.run { self.tableView.reloadData() }
            }
        }
    }

    @objc private func close() { dismiss(animated: true) }

    @objc private func save() {
        Task { await submit() }
    }

    private func submit() async {
        guard let sid = subjectId, let tid = typeId else {
            errorMsg = "请选择科目和题型"
            tableView.reloadData()
            return
        }
        loading = true
        errorMsg = nil
        successMsg = nil
        navigationItem.rightBarButtonItem?.isEnabled = false
        defer {
            loading = false
            navigationItem.rightBarButtonItem?.isEnabled = true
            tableView.reloadData()
        }

        do {
            if tabIndex == 0 {
                guard hasContent(titleText) else { errorMsg = "请填写题目内容"; return }
                try await ErrorNoteRepository.shared.addPrivateWrong(AddPrivateWrongBody(
                    subject_id: sid, question_type_id: tid, title: titleText,
                    answer: answer.isEmpty ? nil : answer,
                    analysis: analysis.isEmpty ? nil : analysis,
                    difficulty: difficulty,
                    personal_note: personalNote.isEmpty ? nil : personalNote
                ))
            } else {
                let items: [BatchQuestionDraft]
                if !batchJson.isEmpty {
                    items = try parseBatchJson(batchJson)
                } else {
                    items = parseBatchText(batchText)
                }
                guard !items.isEmpty else { errorMsg = "没有可导入的有效题目"; return }
                _ = try await ErrorNoteRepository.shared.batchAddPrivateWrong(BatchAddPrivateWrongBody(
                    subject_id: sid, question_type_id: tid, difficulty: difficulty, items: items
                ))
            }
            AddQuestionPrefStore.save(subjectId: sid, questionTypeId: tid, difficulty: difficulty)
            titleText = ""; answer = ""; analysis = ""; personalNote = ""
            batchText = ""; batchJson = ""
            successMsg = "保存成功，可继续添加下一题"
            onSuccess()
        } catch {
            errorMsg = error.localizedDescription
        }
    }

    // MARK: - Table

    private enum Section: Int, CaseIterable {
        case basic, mode, content, status
    }

    override func numberOfSections(in tableView: UITableView) -> Int { Section.allCases.count }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section) {
        case .basic: return "基本信息"
        case .content: return tabIndex == 0 ? "题目内容" : "批量导入"
        default: return nil
        }
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch Section(rawValue: section) {
        case .basic: return 3
        case .mode: return 1
        case .content: return tabIndex == 0 ? 4 : 2
        case .status: return (errorMsg != nil ? 1 : 0) + (successMsg != nil ? 1 : 0)
        default: return 0
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch Section(rawValue: indexPath.section) {
        case .basic:
            let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
            var config = cell.defaultContentConfiguration()
            switch indexPath.row {
            case 0:
                let name = appVM.subjects.first { $0.id == subjectId }.map { "\($0.icon ?? "") \($0.name)" } ?? "选择科目"
                config.text = "科目"
                config.secondaryText = name
            case 1:
                let name = questionTypes.first { $0.id == typeId }?.name ?? "选择题型"
                config.text = "题型"
                config.secondaryText = name
            default:
                config.text = "难度"
                config.secondaryText = DifficultyConstants.options.first { $0.0 == difficulty }?.1 ?? "\(difficulty)"
            }
            cell.contentConfiguration = config
            cell.accessoryType = .disclosureIndicator
            return cell

        case .mode:
            let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
            cell.contentConfiguration = nil
            let seg = UISegmentedControl(items: ["单题添加", "批量导入"])
            seg.selectedSegmentIndex = tabIndex
            seg.addTarget(self, action: #selector(modeChanged(_:)), for: .valueChanged)
            seg.translatesAutoresizingMaskIntoConstraints = false
            cell.contentView.subviews.forEach { $0.removeFromSuperview() }
            cell.contentView.addSubview(seg)
            NSLayoutConstraint.activate([
                seg.leadingAnchor.constraint(equalTo: cell.contentView.leadingAnchor, constant: 16),
                seg.trailingAnchor.constraint(equalTo: cell.contentView.trailingAnchor, constant: -16),
                seg.topAnchor.constraint(equalTo: cell.contentView.topAnchor, constant: 8),
                seg.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor, constant: -8),
            ])
            cell.selectionStyle = .none
            return cell

        case .content:
            let cell = tableView.dequeueReusableCell(withIdentifier: TextInputCell.reuseId, for: indexPath) as! TextInputCell
            if tabIndex == 0 {
                let fields = [("题目 *", titleText), ("答案", answer), ("解析", analysis), ("个人笔记", personalNote)]
                let f = fields[indexPath.row]
                cell.configure(placeholder: f.0, text: f.1) { [weak self] text in
                    guard let self else { return }
                    switch indexPath.row {
                    case 0: self.titleText = text
                    case 1: self.answer = text
                    case 2: self.analysis = text
                    default: self.personalNote = text
                    }
                }
            } else {
                if indexPath.row == 0 {
                    cell.configure(placeholder: "文本模式（--- 分隔）", text: batchText, multiline: true) { [weak self] in self?.batchText = $0 }
                } else {
                    cell.configure(placeholder: "JSON 数组", text: batchJson, multiline: true) { [weak self] in self?.batchJson = $0 }
                }
            }
            return cell

        case .status:
            let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
            var config = cell.defaultContentConfiguration()
            if let errorMsg, indexPath.row == 0 {
                config.text = errorMsg
                config.textProperties.color = .systemRed
            } else {
                config.text = successMsg
                config.textProperties.color = .systemGreen
            }
            cell.contentConfiguration = config
            cell.selectionStyle = .none
            return cell

        default:
            return UITableViewCell()
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard Section(rawValue: indexPath.section) == .basic else { return }
        switch indexPath.row {
        case 0: pickSubject()
        case 1: pickType()
        default: pickDifficulty()
        }
    }

    @objc private func modeChanged(_ seg: UISegmentedControl) {
        tabIndex = seg.selectedSegmentIndex
        tableView.reloadData()
    }

    private func pickSubject() {
        let sheet = UIAlertController(title: "选择科目", message: nil, preferredStyle: .actionSheet)
        for s in appVM.subjects {
            sheet.addAction(UIAlertAction(title: "\(s.icon ?? "") \(s.name)", style: .default) { [weak self] _ in
                self?.subjectId = s.id
                self?.typeId = nil
                Task {
                    self?.questionTypes = (try? await ErrorNoteRepository.shared.getQuestionTypes(subjectId: s.id)) ?? []
                    await MainActor.run { self?.tableView.reloadData() }
                }
            })
        }
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))
        presentPopover(sheet)
    }

    private func pickType() {
        let sheet = UIAlertController(title: "选择题型", message: nil, preferredStyle: .actionSheet)
        for qt in questionTypes {
            sheet.addAction(UIAlertAction(title: qt.name, style: .default) { [weak self] _ in
                self?.typeId = qt.id
                self?.tableView.reloadData()
            })
        }
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))
        presentPopover(sheet)
    }

    private func pickDifficulty() {
        let sheet = UIAlertController(title: "选择难度", message: nil, preferredStyle: .actionSheet)
        for opt in DifficultyConstants.options {
            sheet.addAction(UIAlertAction(title: opt.1, style: .default) { [weak self] _ in
                self?.difficulty = opt.0
                self?.tableView.reloadData()
            })
        }
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))
        presentPopover(sheet)
    }

    private func presentPopover(_ alert: UIAlertController) {
        if let pop = alert.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        }
        present(alert, animated: true)
    }
}

final class TextInputCell: UITableViewCell, UITextViewDelegate {
    static let reuseId = "TextInputCell"
    private let textView = UITextView()
    private var onChange: ((String) -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        textView.font = .preferredFont(forTextStyle: .body)
        textView.delegate = self
        textView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(textView)
        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            textView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            textView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            textView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
            textView.heightAnchor.constraint(greaterThanOrEqualToConstant: 60),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(placeholder: String, text: String, multiline: Bool = true, onChange: @escaping (String) -> Void) {
        self.onChange = onChange
        textView.text = text.isEmpty ? nil : text
        textView.accessibilityLabel = placeholder
        if text.isEmpty {
            // simple placeholder via attributed
            textView.text = placeholder
            textView.textColor = .placeholderText
        } else {
            textView.textColor = .label
        }
        _ = multiline
    }

    func textViewDidBeginEditing(_ textView: UITextView) {
        if textView.textColor == .placeholderText {
            textView.text = ""
            textView.textColor = .label
        }
    }

    func textViewDidChange(_ textView: UITextView) {
        onChange?(textView.text ?? "")
    }
}

/**
 * PDF 导出
 * 对应原 SwiftUI ExportPdfSheet
 */
final class ExportPdfViewController: UITableViewController {
    private let appVM: AppViewModel
    private var subjectId: Int?
    private var source = "private"
    private var count = 10
    private var shuffle = false
    private var loading = false
    private var errorMsg: String?

    init(appVM: AppViewModel) {
        self.appVM = appVM
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "导出错题 PDF"
        subjectId = appVM.selectedSubject ?? appVM.subjects.first?.id
        source = appVM.isAdmin ? "public" : "private"
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "取消", style: .plain, target: self, action: #selector(close))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "导出", style: .done, target: self, action: #selector(exportTapped))
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
    }

    @objc private func close() { dismiss(animated: true) }

    @objc private func exportTapped() {
        Task { await export() }
    }

    private func export() async {
        guard let sid = subjectId else { return }
        loading = true
        navigationItem.rightBarButtonItem?.isEnabled = false
        defer {
            loading = false
            navigationItem.rightBarButtonItem?.isEnabled = true
        }
        do {
            let data = try await ErrorNoteRepository.shared.exportPdf(ExportPdfParams(
                subject_id: sid,
                source: source,
                question_type_id: nil,
                count: count,
                shuffle: shuffle
            ), isAdmin: appVM.isAdmin)
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("错题导出_\(Int(Date().timeIntervalSince1970)).pdf")
            try data.write(to: url)
            let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
            if let pop = activity.popoverPresentationController {
                pop.barButtonItem = navigationItem.rightBarButtonItem
            }
            present(activity, animated: true)
        } catch {
            errorMsg = error.localizedDescription
            tableView.reloadData()
        }
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 2 }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? "说明" : "选项"
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        if section == 0 { return 1 }
        return 4 + (errorMsg != nil ? 1 : 0)
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        var config = cell.defaultContentConfiguration()
        if indexPath.section == 0 {
            config.text = "PDF 结构：前半部分为题目（无答案），后半部分统一附答案与解析。单次最多 50 题。"
            config.textProperties.font = .preferredFont(forTextStyle: .caption1)
            cell.selectionStyle = .none
            cell.accessoryType = .none
        } else {
            switch indexPath.row {
            case 0:
                let name = appVM.subjects.first { $0.id == subjectId }.map { "\($0.icon ?? "") \($0.name)" } ?? "选择科目"
                config.text = "科目"
                config.secondaryText = name
                cell.accessoryType = .disclosureIndicator
            case 1:
                config.text = "错题来源"
                config.secondaryText = sourceLabel
                cell.accessoryType = .disclosureIndicator
            case 2:
                config.text = "导出数量"
                config.secondaryText = "\(count)"
                cell.accessoryType = .disclosureIndicator
            case 3:
                config.text = "随机抽题"
                cell.accessoryType = shuffle ? .checkmark : .none
            default:
                config.text = errorMsg
                config.textProperties.color = .systemRed
                cell.accessoryType = .none
                cell.selectionStyle = .none
            }
        }
        cell.contentConfiguration = config
        return cell
    }

    private var sourceLabel: String {
        switch source {
        case "public": return "公共错题"
        case "mixed": return "混合"
        default: return "个人错题"
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.section == 1 else { return }
        switch indexPath.row {
        case 0: pickSubject()
        case 1: pickSource()
        case 2: pickCount()
        case 3:
            shuffle.toggle()
            tableView.reloadRows(at: [indexPath], with: .none)
        default: break
        }
    }

    private func pickSubject() {
        let sheet = UIAlertController(title: "选择科目", message: nil, preferredStyle: .actionSheet)
        for s in appVM.subjects {
            sheet.addAction(UIAlertAction(title: "\(s.icon ?? "") \(s.name)", style: .default) { [weak self] _ in
                self?.subjectId = s.id
                self?.tableView.reloadData()
            })
        }
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))
        present(sheet, animated: true)
    }

    private func pickSource() {
        let sheet = UIAlertController(title: "错题来源", message: nil, preferredStyle: .actionSheet)
        if appVM.isAdmin {
            sheet.addAction(UIAlertAction(title: "公共错题", style: .default) { [weak self] _ in
                self?.source = "public"; self?.tableView.reloadData()
            })
        } else {
            [("个人错题", "private"), ("公共错题", "public"), ("混合", "mixed")].forEach { title, value in
                sheet.addAction(UIAlertAction(title: title, style: .default) { [weak self] _ in
                    self?.source = value; self?.tableView.reloadData()
                })
            }
        }
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))
        present(sheet, animated: true)
    }

    private func pickCount() {
        let sheet = UIAlertController(title: "导出数量", message: nil, preferredStyle: .actionSheet)
        for n in [5, 10, 20, 30, 50] {
            sheet.addAction(UIAlertAction(title: "\(n)", style: .default) { [weak self] _ in
                self?.count = n; self?.tableView.reloadData()
            })
        }
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))
        present(sheet, animated: true)
    }
}
