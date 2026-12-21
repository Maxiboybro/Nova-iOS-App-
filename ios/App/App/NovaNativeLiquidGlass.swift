import UIKit

@MainActor
public final class NovaLiquidGlassDockView: UIView {
    public var onAction: ((String) -> Void)?
    public private(set) var currentStyle: String = "regular"
    public private(set) var userVisible: Bool = false
    private var keyboardHidden: Bool = false

    private var containerEffectView: UIVisualEffectView?
    private var itemViews: [UIVisualEffectView] = []
    private let stackView = UIStackView()

    public static var isRealLiquidGlassAvailable: Bool {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            return true
        }
        #endif
        return false
    }

    public override init(frame: CGRect) {
        super.init(frame: frame)
        setupView()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupView()
    }

    private func setupView() {
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = .clear
        isHidden = true
        alpha = 0

        let outerView: UIVisualEffectView
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            let container = UIGlassContainerEffect()
            container.spacing = 10
            outerView = UIVisualEffectView(effect: container)
        } else {
            outerView = makeFallbackContainerView()
        }
        #else
        outerView = makeFallbackContainerView()
        #endif

        outerView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(outerView)
        NSLayoutConstraint.activate([
            outerView.topAnchor.constraint(equalTo: topAnchor),
            outerView.bottomAnchor.constraint(equalTo: bottomAnchor),
            outerView.leadingAnchor.constraint(equalTo: leadingAnchor),
            outerView.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])
        self.containerEffectView = outerView

        stackView.axis = .horizontal
        stackView.alignment = .center
        stackView.distribution = .equalSpacing
        stackView.spacing = 8
        stackView.translatesAutoresizingMaskIntoConstraints = false
        outerView.contentView.addSubview(stackView)

        NSLayoutConstraint.activate([
            stackView.topAnchor.constraint(equalTo: outerView.contentView.topAnchor, constant: 4),
            stackView.bottomAnchor.constraint(equalTo: outerView.contentView.bottomAnchor, constant: -4),
            stackView.leadingAnchor.constraint(equalTo: outerView.contentView.leadingAnchor, constant: 6),
            stackView.trailingAnchor.constraint(equalTo: outerView.contentView.trailingAnchor, constant: -6)
        ])

        let actions: [(id: String, symbol: String, label: String)] = [
            ("home", "sparkles", "Nova"),
            ("search", "magnifyingglass", "Suche"),
            ("new", "plus.bubble.fill", "Neu"),
            ("voice", "waveform", "Sprache")
        ]

        for item in actions {
            let pill = makeGlassButton(actionId: item.id, symbolName: item.symbol, accessibilityLabel: item.label)
            itemViews.append(pill)
            stackView.addArrangedSubview(pill)
        }
    }

    private func makeFallbackContainerView() -> UIVisualEffectView {
        let blur = UIBlurEffect(style: .systemUltraThinMaterialDark)
        let view = UIVisualEffectView(effect: blur)
        view.layer.cornerRadius = 26
        view.clipsToBounds = true
        view.layer.borderWidth = 0.5
        view.layer.borderColor = UIColor.white.withAlphaComponent(0.18).cgColor
        return view
    }

    private func makeGlassEffect(style: String) -> UIVisualEffect {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            let glassStyle: UIGlassEffect.Style = (style == "clear") ? .clear : .regular
            let effect = UIGlassEffect(style: glassStyle)
            effect.isInteractive = true
            return effect
        }
        #endif
        return UIBlurEffect(style: .systemUltraThinMaterialDark)
    }

    private func makeGlassButton(actionId: String, symbolName: String, accessibilityLabel: String) -> UIVisualEffectView {
        let effectView = UIVisualEffectView(effect: makeGlassEffect(style: currentStyle))
        effectView.translatesAutoresizingMaskIntoConstraints = false

        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            effectView.cornerConfiguration = .corners(radius: 20.0)
        } else {
            effectView.layer.cornerRadius = 20
            effectView.clipsToBounds = true
            effectView.layer.borderWidth = 0.5
            effectView.layer.borderColor = UIColor.white.withAlphaComponent(0.16).cgColor
        }
        #else
        effectView.layer.cornerRadius = 20
        effectView.clipsToBounds = true
        effectView.layer.borderWidth = 0.5
        effectView.layer.borderColor = UIColor.white.withAlphaComponent(0.16).cgColor
        #endif

        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        let config = UIImage.SymbolConfiguration(pointSize: 16, weight: .semibold)
        button.setImage(UIImage(systemName: symbolName, withConfiguration: config), for: .normal)
        button.tintColor = .white
        button.accessibilityLabel = accessibilityLabel
        button.addAction(UIAction { [weak self] _ in
            let gen = UIImpactFeedbackGenerator(style: .light)
            gen.impactOccurred()
            self?.onAction?(actionId)
        }, for: .touchUpInside)

        effectView.contentView.addSubview(button)
        NSLayoutConstraint.activate([
            effectView.widthAnchor.constraint(equalToConstant: 40),
            effectView.heightAnchor.constraint(equalToConstant: 40),
            button.topAnchor.constraint(equalTo: effectView.contentView.topAnchor),
            button.bottomAnchor.constraint(equalTo: effectView.contentView.bottomAnchor),
            button.leadingAnchor.constraint(equalTo: effectView.contentView.leadingAnchor),
            button.trailingAnchor.constraint(equalTo: effectView.contentView.trailingAnchor)
        ])
        return effectView
    }

    public func updateStyle(_ style: String) {
        let normalized = (style.lowercased() == "clear") ? "clear" : "regular"
        currentStyle = normalized
        for pill in itemViews {
            pill.effect = makeGlassEffect(style: normalized)
        }
    }

    public func setUserVisible(_ visible: Bool, animated: Bool = true) {
        userVisible = visible
        applyVisibility(animated: animated)
    }

    public func setKeyboardHidden(_ hidden: Bool) {
        keyboardHidden = hidden
        applyVisibility(animated: true)
    }

    private func applyVisibility(animated: Bool) {
        let shouldShow = userVisible && !keyboardHidden
        let changes = {
            self.alpha = shouldShow ? 1.0 : 0.0
            self.transform = shouldShow ? .identity : CGAffineTransform(translationX: 0, y: -12).scaledBy(x: 0.94, y: 0.94)
        }
        if shouldShow {
            self.isHidden = false
        }
        if animated {
            UIView.animate(withDuration: 0.25, delay: 0, usingSpringWithDamping: 0.85, initialSpringVelocity: 0.5, options: [.beginFromCurrentState, .allowUserInteraction], animations: changes) { _ in
                if !shouldShow {
                    self.isHidden = true
                }
            }
        } else {
            changes()
            self.isHidden = !shouldShow
        }
    }
}
