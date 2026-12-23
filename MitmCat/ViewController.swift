import UIKit

final class ViewController: UIViewController {
    private let manager = TunnelManager()
    private var captures: [Capture] = []
    private var refreshTimer: Timer?

    private let statusLabel = UILabel()
    private let errorLabel = UILabel()
    private let actionButton = UIButton(type: .system)
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let hintLabel = UILabel()
    private let tableView = UITableView(frame: .zero, style: .plain)
    private let emptyLabel = UILabel()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "MitmCat"
        view.backgroundColor = .systemBackground

        statusLabel.font = .preferredFont(forTextStyle: .headline)
        errorLabel.font = .preferredFont(forTextStyle: .footnote)
        errorLabel.textColor = .systemRed
        errorLabel.numberOfLines = 0

        actionButton.setTitle("Start VPN", for: .normal)
        actionButton.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        actionButton.addTarget(self, action: #selector(toggleVPN), for: .touchUpInside)

        spinner.hidesWhenStopped = true

        hintLabel.font = .preferredFont(forTextStyle: .footnote)
        hintLabel.textColor = .secondaryLabel
        hintLabel.numberOfLines = 0
        hintLabel.text = """
        Intercepts HTTP/HTTPS from apps that use the system proxy and shows every \
        request/response. HTTPS uses the CVE-2026-114015 malformed-leaf trick \
        (no CA install), so it works on iOS versions before the fix.
        """

        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 56

        emptyLabel.text = "No captures yet.\nOpen Safari or an app to generate traffic."
        emptyLabel.textColor = .secondaryLabel
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.isHidden = false
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        tableView.addSubview(emptyLabel)

        let header = UIStackView(arrangedSubviews: [
            statusLabel,
            errorLabel,
            actionButton,
            spinner,
            hintLabel,
        ])
        header.axis = .vertical
        header.spacing = 8
        header.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(header)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(tableView)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),

            tableView.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 12),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            emptyLabel.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: tableView.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(greaterThanOrEqualTo: tableView.leadingAnchor, constant: 24),
            emptyLabel.trailingAnchor.constraint(lessThanOrEqualTo: tableView.trailingAnchor, constant: -24),
        ])

        let refreshItem = UIBarButtonItem(
            barButtonSystemItem: .refresh,
            target: self,
            action: #selector(refreshNow)
        )
        let clearItem = UIBarButtonItem(
            title: "Clear",
            style: .plain,
            target: self,
            action: #selector(clearCaptures)
        )
        navigationItem.rightBarButtonItems = [clearItem, refreshItem]

        manager.onChange = { [weak self] in
            self?.refreshStatus()
        }
        refreshStatus()
        startTimer()
    }

    deinit {
        refreshTimer?.invalidate()
    }

    private func refreshStatus() {
        statusLabel.text = "Status: \(manager.statusText)"
        errorLabel.text = manager.lastError
        errorLabel.isHidden = manager.lastError == nil
        actionButton.setTitle(
            manager.isConnectedOrConnecting ? "Stop VPN" : "Start VPN",
            for: .normal
        )
        actionButton.isEnabled = manager.status != .disconnecting
    }

    private func startTimer() {
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshCaptures()
            }
        }
    }

    @objc private func refreshNow() {
        refreshCaptures()
    }

    @objc private func clearCaptures() {
        manager.sendMessage("__clear_captures__") { [weak self] _ in
            Task { @MainActor in
                self?.captures = []
                self?.tableView.reloadData()
                self?.updateEmptyState()
            }
        }
    }

    private func refreshCaptures() {
        guard manager.status == .connected else { return }
        manager.sendMessage("__captures__") { [weak self] data in
            guard let data else { return }
            guard let decoded = try? JSONDecoder().decode([Capture].self, from: data) else {
                return
            }
            Task { @MainActor in
                guard let self else { return }
                if decoded.count != self.captures.count || decoded.first?.id != self.captures.first?.id {
                    self.captures = decoded
                    self.tableView.reloadData()
                    self.updateEmptyState()
                }
            }
        }
    }

    private func updateEmptyState() {
        emptyLabel.isHidden = !captures.isEmpty
    }

    @objc private func toggleVPN() {
        if manager.isConnectedOrConnecting {
            manager.disconnect()
            return
        }
        spinner.startAnimating()
        actionButton.isEnabled = false
        Task { @MainActor in
            await manager.connect()
            spinner.stopAnimating()
            refreshStatus()
        }
    }
}

extension ViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        captures.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: indexPath)
        let capture = captures[indexPath.row]
        var content = cell.defaultContentConfiguration()
        content.text = capture.displayTitle
        content.textProperties.font = .preferredFont(forTextStyle: .subheadline)
        content.textProperties.numberOfLines = 2
        let statusText = capture.status > 0 ? "\(capture.status)" : "ERR"
        content.secondaryText = "\(statusText) · \(capture.durationMs) ms · \(capture.respSize) B"
        content.secondaryTextProperties.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        cell.contentConfiguration = content
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let detail = CaptureDetailViewController(capture: captures[indexPath.row])
        navigationController?.pushViewController(detail, animated: true)
    }
}

final class CaptureDetailViewController: UIViewController {
    private let capture: Capture
    private let textView = UITextView()

    init(capture: Capture) {
        self.capture = capture
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "\(capture.method) \(capture.host)"
        view.backgroundColor = .systemBackground
        textView.isEditable = false
        textView.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        textView.text = capture.detailText
        textView.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        textView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(textView)
        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            textView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            textView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }
}
