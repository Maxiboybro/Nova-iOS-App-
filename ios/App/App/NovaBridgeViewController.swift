import UIKit
import Capacitor

open class NovaBridgeViewController: CAPBridgeViewController {
    private var liquidGlassDock: NovaLiquidGlassDockView?
    private var dockMounted = false

    public var isNativeLiquidGlassActive: Bool {
        NovaLiquidGlassDockView.isRealLiquidGlassAvailable
    }

    override open func capacitorDidLoad() {
        bridge?.registerPluginInstance(NovaNativePlugin())
    }

    override open func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        mountLiquidGlassDockIfNeeded()
        injectLiquidGlassFlag()
    }

    private func mountLiquidGlassDockIfNeeded() {
        guard !dockMounted else { return }
        dockMounted = true

        let dock = NovaLiquidGlassDockView()
        dock.onAction = { [weak self] action in
            self?.handleDockAction(action)
        }
        view.addSubview(dock)
        NSLayoutConstraint.activate([
            dock.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 6),
            dock.centerXAnchor.constraint(equalTo: view.centerXAnchor)
        ])
        self.liquidGlassDock = dock

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(onKeyboardWillShow),
            name: UIResponder.keyboardWillShowNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(onKeyboardWillHide),
            name: UIResponder.keyboardWillHideNotification,
            object: nil
        )
    }

    @objc private func onKeyboardWillShow() {
        liquidGlassDock?.setKeyboardHidden(true)
    }

    @objc private func onKeyboardWillHide() {
        liquidGlassDock?.setKeyboardHidden(false)
    }

    private func injectLiquidGlassFlag() {
        let active = isNativeLiquidGlassActive ? "true" : "false"
        let js = "window.__NOVA_NATIVE_LIQUID_GLASS__ = \(active);"
        webView?.evaluateJavaScript(js, completionHandler: nil)
    }

    private func handleDockAction(_ action: String) {
        let safeAction = action.replacingOccurrences(of: "'", with: "")
        let js = """
        (function(){
          try {
            window.dispatchEvent(new CustomEvent('nova:liquid-glass-action', { detail: { action: '\(safeAction)' } }));
            if ('\(safeAction)' === 'search') {
              if (typeof window.novaOpenCmdK === 'function') { window.novaOpenCmdK(); }
              else { var s = document.querySelector('#draft, input[type="search"]'); if (s) s.focus(); }
            } else if ('\(safeAction)' === 'new') {
              var b = document.querySelector('[data-act="new-bot"]'); if (b) b.click();
            } else if ('\(safeAction)' === 'voice') {
              var c = document.querySelector('[data-act="call"], [data-act="mic"]'); if (c) c.click();
            } else if ('\(safeAction)' === 'home') {
              var h = document.querySelector('[data-act="back"]'); if (h) h.click();
            }
          } catch(e) {}
        })();
        """
        webView?.evaluateJavaScript(js, completionHandler: nil)
    }

    public func setLiquidGlassDock(visible: Bool?, style: String?) -> (visible: Bool, style: String) {
        mountLiquidGlassDockIfNeeded()
        if let style = style, !style.isEmpty {
            liquidGlassDock?.updateStyle(style)
        }
        if let visible = visible {
            liquidGlassDock?.setUserVisible(visible, animated: true)
        }
        return (
            visible: liquidGlassDock?.userVisible ?? false,
            style: liquidGlassDock?.currentStyle ?? "regular"
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}
