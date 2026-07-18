import UIKit

/**
 * 错题卡片 Cell
 * 对应 Web 端 components/WrongQuestionCard.tsx
 */
final class WrongQuestionCardCell: UITableViewCell {
    static let reuseId = "WrongQuestionCardCell"

    private let card = UIView()
    private let tagsStack = UIStackView()
    private let htmlView = HtmlContentWebView()
    private let noteContainer = UIView()
    private let noteTitle = UILabel()
    private let noteBody = UILabel()
    private let metaLabel = UILabel()
    private let actionsStack = UIStackView()

    private var onViewDetail: (() -> Void)?
    private var onContribute: (() -> Void)?
    private var onCollect: (() -> Void)?
    private var onDelete: (() -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        card.backgroundColor = .systemBackground
        card.layer.cornerRadius = 12
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = 0.06
        card.layer.shadowRadius = 4
        card.layer.shadowOffset = CGSize(width: 0, height: 2)
        card.translatesAutoresizingMaskIntoConstraints = false

        tagsStack.axis = .horizontal
        tagsStack.spacing = 6
        tagsStack.alignment = .center

        noteTitle.font = .systemFont(ofSize: 12, weight: .bold)
        noteTitle.textColor = .systemOrange
        noteTitle.text = "个人笔记"
        noteBody.font = .preferredFont(forTextStyle: .subheadline)
        noteBody.numberOfLines = 0
        let noteStack = UIStackView(arrangedSubviews: [noteTitle, noteBody])
        noteStack.axis = .vertical
        noteStack.spacing = 4
        noteStack.translatesAutoresizingMaskIntoConstraints = false
        noteContainer.backgroundColor = UIColor.systemYellow.withAlphaComponent(0.1)
        noteContainer.layer.cornerRadius = 6
        noteContainer.addSubview(noteStack)
        NSLayoutConstraint.activate([
            noteStack.topAnchor.constraint(equalTo: noteContainer.topAnchor, constant: 8),
            noteStack.leadingAnchor.constraint(equalTo: noteContainer.leadingAnchor, constant: 8),
            noteStack.trailingAnchor.constraint(equalTo: noteContainer.trailingAnchor, constant: -8),
            noteStack.bottomAnchor.constraint(equalTo: noteContainer.bottomAnchor, constant: -8),
        ])

        metaLabel.font = .preferredFont(forTextStyle: .caption1)
        metaLabel.textColor = .secondaryLabel

        actionsStack.axis = .horizontal
        actionsStack.spacing = 12
        actionsStack.alignment = .center

        let main = UIStackView(arrangedSubviews: [tagsStack, htmlView, noteContainer, metaLabel, actionsStack])
        main.axis = .vertical
        main.spacing = 8
        main.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(card)
        card.addSubview(main)

        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            card.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 4),
            card.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -4),
            card.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -6),
            main.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            main.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
            main.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -12),
            main.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
            htmlView.heightAnchor.constraint(greaterThanOrEqualToConstant: 40),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(
        displayIndex: Int,
        title: String,
        difficulty: Int,
        subjectName: String?,
        typeName: String?,
        isPrivate: Bool,
        collectCount: Int?,
        source: String?,
        personalNote: String?,
        showDelete: Bool,
        showContribute: Bool,
        showCollect: Bool,
        onViewDetail: @escaping () -> Void,
        onContribute: @escaping () -> Void,
        onCollect: @escaping () -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.onViewDetail = onViewDetail
        self.onContribute = onContribute
        self.onCollect = onCollect
        self.onDelete = onDelete

        tagsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let indexLabel = UILabel()
        indexLabel.text = "第 \(displayIndex) 题"
        indexLabel.font = .preferredFont(forTextStyle: .subheadline)
        tagsStack.addArrangedSubview(indexLabel)
        tagsStack.addArrangedSubview(TagLabel(text: DifficultyConstants.labels[safe: difficulty] ?? "未知"))
        if let s = subjectName { tagsStack.addArrangedSubview(TagLabel(text: s, color: .systemPurple)) }
        if let t = typeName { tagsStack.addArrangedSubview(TagLabel(text: t, color: .systemIndigo)) }
        tagsStack.addArrangedSubview(UIView())

        htmlView.load(content: title)

        if let note = personalNote, !note.isEmpty {
            noteContainer.isHidden = false
            noteBody.text = note
        } else {
            noteContainer.isHidden = true
        }

        metaLabel.text = isPrivate ? "来源：\(source ?? "-")" : "被收藏 \(collectCount ?? 0) 次"

        actionsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        actionsStack.addArrangedSubview(UIView())
        actionsStack.addArrangedSubview(makeButton("详情", action: #selector(tapDetail)))
        if showContribute { actionsStack.addArrangedSubview(makeButton("贡献", action: #selector(tapContribute))) }
        if showCollect { actionsStack.addArrangedSubview(makeButton("划归", action: #selector(tapCollect))) }
        if showDelete {
            let btn = makeButton("删除", action: #selector(tapDelete))
            btn.setTitleColor(.systemRed, for: .normal)
            actionsStack.addArrangedSubview(btn)
        }
    }

    private func makeButton(_ title: String, action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .preferredFont(forTextStyle: .subheadline)
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    @objc private func tapDetail() { onViewDetail?() }
    @objc private func tapContribute() { onContribute?() }
    @objc private func tapCollect() { onCollect?() }
    @objc private func tapDelete() { onDelete?() }
}
