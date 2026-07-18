import UIKit
import WebKit

// MARK: - Safe subscript

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

// MARK: - Alert helper

extension UIViewController {
    func presentAlert(title: String = "提示", message: String, onOK: (() -> Void)? = nil) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "确定", style: .default) { _ in onOK?() })
        present(alert, animated: true)
    }

    func presentConfirm(
        title: String,
        message: String,
        confirmTitle: String = "确认",
        onConfirm: @escaping () -> Void
    ) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(title: confirmTitle, style: .destructive) { _ in onConfirm() })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        if let pop = alert.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
        }
        present(alert, animated: true)
    }
}

// MARK: - Tag label

final class TagLabel: UILabel {
    init(text: String, color: UIColor = .systemBlue) {
        super.init(frame: .zero)
        self.text = text
        font = .preferredFont(forTextStyle: .caption2)
        textColor = color
        backgroundColor = color.withAlphaComponent(0.12)
        textAlignment = .center
        layer.cornerRadius = 8
        layer.masksToBounds = true
        translatesAutoresizingMaskIntoConstraints = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + 12, height: size.height + 4)
    }
}

// MARK: - HTML content (WKWebView)

final class HtmlContentWebView: UIView {
    private let webView: WKWebView = {
        let wv = WKWebView()
        wv.isOpaque = false
        wv.backgroundColor = .clear
        wv.scrollView.isScrollEnabled = false
        wv.translatesAutoresizingMaskIntoConstraints = false
        return wv
    }()

    private var heightConstraint: NSLayoutConstraint?

    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(webView)
        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: topAnchor),
            webView.leadingAnchor.constraint(equalTo: leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        let h = heightAnchor.constraint(equalToConstant: 40)
        h.priority = .defaultHigh
        h.isActive = true
        heightConstraint = h
        webView.navigationDelegate = self
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func load(content: String) {
        let baseURL = ImageStorage.webViewBaseURL()
        webView.loadHTMLString(wrapHtmlForWebView(content), baseURL: baseURL)
    }
}

extension HtmlContentWebView: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        webView.evaluateJavaScript("document.body.scrollHeight") { [weak self] result, _ in
            guard let height = result as? CGFloat, height > 0 else { return }
            self?.heightConstraint?.constant = max(height, 40)
            self?.invalidateIntrinsicContentSize()
            self?.superview?.setNeedsLayout()
        }
    }
}

// MARK: - User switcher

final class UserSwitcherView: UIView {
    var onTokenChange: ((String) -> Void)?

    private let captionLabel: UILabel = {
        let l = UILabel()
        l.text = "当前账号"
        l.font = .preferredFont(forTextStyle: .caption1)
        l.textColor = .secondaryLabel
        return l
    }()

    private let roleLabel = TagLabel(text: "", color: .systemBlue)
    private let nameLabel: UILabel = {
        let l = UILabel()
        l.font = .preferredFont(forTextStyle: .body)
        l.font = .systemFont(ofSize: 16, weight: .medium)
        return l
    }()

    private let spinner = UIActivityIndicatorView(style: .medium)
    private let accountButton = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        let roleRow = UIStackView(arrangedSubviews: [roleLabel, nameLabel, UIView()])
        roleRow.axis = .horizontal
        roleRow.spacing = 8
        roleRow.alignment = .center

        accountButton.setTitle("切换账号 ▾", for: .normal)
        accountButton.contentHorizontalAlignment = .leading
        accountButton.addTarget(self, action: #selector(showAccountMenu), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [captionLabel, roleRow, spinner, accountButton])
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
        ])
        spinner.hidesWhenStopped = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(user: CurrentUser?, loading: Bool) {
        if loading {
            spinner.startAnimating()
            roleLabel.isHidden = true
            nameLabel.isHidden = true
        } else {
            spinner.stopAnimating()
            roleLabel.isHidden = false
            nameLabel.isHidden = false
            if let user {
                roleLabel.text = user.isAdmin ? "管理员" : "访客"
                roleLabel.textColor = user.isAdmin ? .systemOrange : .systemBlue
                roleLabel.backgroundColor = (user.isAdmin ? UIColor.systemOrange : UIColor.systemBlue).withAlphaComponent(0.15)
                nameLabel.text = user.username
            } else {
                roleLabel.text = "未登录"
                nameLabel.text = ""
            }
        }
        let current = UserConstants.userAccounts.first { $0.token == APIClient.shared.authToken }
        accountButton.setTitle("\(current?.label ?? "切换账号") ▾", for: .normal)
    }

    @objc private func showAccountMenu() {
        guard let vc = parentViewController else { return }
        let sheet = UIAlertController(title: "切换账号", message: nil, preferredStyle: .actionSheet)
        for account in UserConstants.userAccounts {
            sheet.addAction(UIAlertAction(title: account.label, style: .default) { [weak self] _ in
                self?.onTokenChange?(account.token)
            })
        }
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = accountButton
            pop.sourceRect = accountButton.bounds
        }
        vc.present(sheet, animated: true)
    }
}

extension UIView {
    var parentViewController: UIViewController? {
        var responder: UIResponder? = self
        while let r = responder {
            if let vc = r as? UIViewController { return vc }
            responder = r.next
        }
        return nil
    }
}
