import Combine
import UIKit

@MainActor
final class ProxyLogViewController: UIViewController {
    private let store: CaptureStore
    private let textView = UITextView()
    private let emptyStack = UIStackView()
    private let emptyTitleLabel = UILabel()
    private let emptyMessageLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .medium)
    private lazy var toast = ToastPresenter(hostView: view)
    private var cancellables: Set<AnyCancellable> = []

    init(store: CaptureStore) {
        self.store = store
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Proxy Logs"
        view.backgroundColor = .systemGroupedBackground

        navigationItem.leftBarButtonItem = UIBarButtonItem(
            title: "Done",
            style: .done,
            target: self,
            action: #selector(dismissSelf)
        )

        textView.translatesAutoresizingMaskIntoConstraints = false
        textView.isEditable = false
        textView.isSelectable = true
        textView.font = .monospacedSystemFont(ofSize: 11.5, weight: .regular)
        textView.textColor = .label
        textView.backgroundColor = .secondarySystemGroupedBackground
        textView.textContainerInset = UIEdgeInsets(top: 14, left: 14, bottom: 14, right: 14)

        emptyTitleLabel.font = .preferredFont(forTextStyle: .headline)
        emptyTitleLabel.textColor = .label
        emptyTitleLabel.textAlignment = .center

        emptyMessageLabel.font = .preferredFont(forTextStyle: .subheadline)
        emptyMessageLabel.textColor = .secondaryLabel
        emptyMessageLabel.textAlignment = .center
        emptyMessageLabel.numberOfLines = 0

        emptyStack.axis = .vertical
        emptyStack.spacing = 8
        emptyStack.alignment = .center
        emptyStack.translatesAutoresizingMaskIntoConstraints = false
        emptyStack.addArrangedSubview(emptyTitleLabel)
        emptyStack.addArrangedSubview(emptyMessageLabel)

        spinner.hidesWhenStopped = true
        spinner.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(textView)
        view.addSubview(emptyStack)
        view.addSubview(spinner)

        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            textView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            textView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            emptyStack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyStack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyStack.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 32),
            emptyStack.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -32),

            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])

        store.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.refreshUI()
            }
            .store(in: &cancellables)

        refreshUI()
        Task { @MainActor in
            await store.fetchProxyLog()
        }
    }

    private func refreshUI() {
        let connected = store.isEffectivelyConnected
        let trimmed = store.proxyLog.trimmingCharacters(in: .whitespacesAndNewlines)

        if connected {
            var items: [UIBarButtonItem] = []
            if !trimmed.isEmpty {
                let clearItem = UIBarButtonItem(title: "Clear", style: .plain, target: self, action: #selector(clearLogs))
                clearItem.tintColor = .systemRed
                let copyItem = UIBarButtonItem(title: "Copy", style: .plain, target: self, action: #selector(copyLogs))
                items.append(clearItem)
                items.append(copyItem)
            }
            let refreshItem = UIBarButtonItem(title: "Refresh", style: .plain, target: self, action: #selector(refreshLogs))
            items.append(refreshItem)
            navigationItem.rightBarButtonItems = items
        } else {
            navigationItem.rightBarButtonItems = nil
        }

        if !connected {
            spinner.stopAnimating()
            textView.isHidden = true
            emptyStack.isHidden = false
            emptyTitleLabel.text = "Proxy Not Running"
            emptyMessageLabel.text = "Start the VPN tunnel to view logs from the Packet Tunnel extension."
        } else if store.isLoadingLog && trimmed.isEmpty {
            spinner.startAnimating()
            textView.isHidden = true
            emptyStack.isHidden = true
        } else if trimmed.isEmpty {
            spinner.stopAnimating()
            textView.isHidden = true
            emptyStack.isHidden = false
            emptyTitleLabel.text = "No Proxy Logs"
            emptyMessageLabel.text = "Log entries from the embedded Go proxy will appear here."
        } else {
            spinner.stopAnimating()
            textView.isHidden = false
            emptyStack.isHidden = true
            textView.text = store.proxyLog
        }
    }

    @objc private func dismissSelf() {
        dismiss(animated: true)
    }

    @objc private func refreshLogs() {
        Task { @MainActor in
            await store.fetchProxyLog()
        }
    }

    @objc private func copyLogs() {
        toast.copy(store.proxyLog, label: "Copied Logs")
    }

    @objc private func clearLogs() {
        Task { @MainActor in
            await store.clearProxyLog()
        }
    }
}
