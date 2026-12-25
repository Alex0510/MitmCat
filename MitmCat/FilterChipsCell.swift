import UIKit

final class FilterChipsCell: UITableViewCell {
    static let reuseIdentifier = "FilterChipsCell"

    var onSelect: ((CaptureFilter) -> Void)?

    private let scrollView = UIScrollView()
    private let stackView = UIStackView()
    private var buttons: [CaptureFilter: UIButton] = [:]

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        contentView.backgroundColor = .clear

        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        stackView.axis = .horizontal
        stackView.spacing = 8
        stackView.alignment = .center
        stackView.translatesAutoresizingMaskIntoConstraints = false

        scrollView.addSubview(stackView)
        contentView.addSubview(scrollView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 2),
            scrollView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -2),
            scrollView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            scrollView.heightAnchor.constraint(equalToConstant: 34),

            stackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            stackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            stackView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 2),
            stackView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -2),
            stackView.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor),
        ])

        for filter in CaptureFilter.allCases {
            let button = UIButton(type: .system)
            button.layer.cornerRadius = 15
            button.layer.cornerCurve = .continuous
            button.clipsToBounds = true
            button.addAction(UIAction { [weak self] _ in
                Haptics.selection()
                self?.onSelect?(filter)
            }, for: .touchUpInside)
            stackView.addArrangedSubview(button)
            buttons[filter] = button
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(selected: CaptureFilter, counts: [CaptureFilter: Int]) {
        for filter in CaptureFilter.allCases {
            guard let button = buttons[filter] else { continue }
            let isSelected = (filter == selected)
            let count = counts[filter] ?? 0

            let title = NSMutableAttributedString(
                string: filter.localizedTitle,
                attributes: [
                    .font: UIFont.systemFont(ofSize: 12, weight: .semibold),
                    .foregroundColor: isSelected ? UIColor.white : UIColor.label,
                ]
            )
            if count > 0 || filter == .all {
                title.append(NSAttributedString(
                    string: " \(count)",
                    attributes: [
                        .font: UIFont.monospacedSystemFont(ofSize: 10.5, weight: .medium),
                        .foregroundColor: isSelected ? UIColor.white.withAlphaComponent(0.85) : UIColor.secondaryLabel,
                    ]
                ))
            }

            var config = UIButton.Configuration.plain()
            config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 11, bottom: 6, trailing: 11)
            config.attributedTitle = AttributedString(title)
            button.configuration = config
            button.backgroundColor = isSelected ? tintColor : .secondarySystemGroupedBackground
        }
    }
}
