import UIKit

protocol AuthViewControllerDelegate: AnyObject {
    func didAuthenticate(_ viewController: AuthViewController)
}

final class AuthViewController: UIViewController {
    private enum Strings {
        static let login = "Войти"
        static let loggingIn = "Вход…"
        static let errorTitle = "Что-то пошло не так("
        static let unavailable = "Вход пока недоступен. Попробуйте позже."
        static let loginFailed = "Не удалось войти в систему"
        static let ok = "Ок"
    }

    private static let showWebViewSegueIdentifier = "ShowWebView"

    weak var delegate: AuthViewControllerDelegate?

    @IBOutlet private weak var loginButton: UIButton?

    private var tokenStorage = OAuth2TokenStorage.shared
    private var configurationProvider: () throws -> AuthConfiguration = { try AuthConfiguration.load() }
    private var serviceProvider: (AuthConfiguration) -> OAuthTokenFetching = { _ in OAuth2Service.shared }
    private var configuration: AuthConfiguration?
    private var service: OAuthTokenFetching?
    private weak var activeWebViewController: WebViewViewController?
    private var attemptID: UUID?

    func configure(
        tokenStorage: OAuth2TokenStorage,
        configurationProvider: @escaping () throws -> AuthConfiguration = { try AuthConfiguration.load() },
        serviceProvider: @escaping (AuthConfiguration) -> OAuthTokenFetching = { _ in OAuth2Service.shared }
    ) {
        self.tokenStorage = tokenStorage
        self.configurationProvider = configurationProvider
        self.serviceProvider = serviceProvider
    }

    deinit {
        service?.cancel()
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        loginButton?.layer.cornerRadius = 16
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.navigationBar.barStyle = .black
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        guard segue.identifier == Self.showWebViewSegueIdentifier,
              let webViewController = segue.destination as? WebViewViewController,
              let configuration else { return }
        webViewController.configure(configuration: configuration)
        webViewController.delegate = self
        activeWebViewController = webViewController
    }

    @IBAction private func didTapLoginButton(_ sender: UIButton) {
        guard attemptID == nil,
              presentedViewController == nil,
              navigationController?.topViewController === self else { return }
        do {
            let configuration = try configurationProvider()
            self.configuration = configuration
            service = serviceProvider(configuration)
            attemptID = UUID()
            setLoading(true)
            performSegue(withIdentifier: Self.showWebViewSegueIdentifier, sender: nil)
        } catch {
            print(OAuth2Diagnostics.requestError(error))
            showError(error)
        }
    }

    private func setLoading(_ isLoading: Bool) {
        loginButton?.isEnabled = !isLoading
        loginButton?.setTitle(isLoading ? Strings.loggingIn : Strings.login, for: .normal)
        loginButton?.alpha = isLoading ? 0.6 : 1
    }

    private func finishAttempt() {
        attemptID = nil
        activeWebViewController = nil
        configuration = nil
        service?.cancel()
        service = nil
        setLoading(false)
    }

    private func showError(_ error: Error) {
        guard presentedViewController == nil else { return }
        let message = error is AuthConfigurationError ? Strings.unavailable : Strings.loginFailed
        let alert = UIAlertController(title: Strings.errorTitle, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: Strings.ok, style: .default))
        present(alert, animated: true)
    }

    private func exchangeCode(_ code: String, attempt: UUID) {
        UIBlockingProgressHUD.show()
        service?.fetchAuthToken(code: code) { [weak self] result in
            guard let self, self.attemptID == attempt else { return }
            UIBlockingProgressHUD.dismiss()
            self.finishAttempt()
            switch result {
            case .success(let token):
                do {
                    try self.tokenStorage.store(token)
                    self.delegate?.didAuthenticate(self)
                } catch {
                    self.showError(error)
                }
            case .failure(let error):
                if error as? OAuth2ServiceError != .cancelled {
                    self.showError(error)
                }
            }
        }
    }

    private func finishWebView(_ viewController: WebViewViewController, result: Result<String, Error>) {
        guard activeWebViewController === viewController, let attempt = attemptID else { return }
        activeWebViewController = nil
        navigationController?.popToViewController(self, animated: true)
        let completion = { [weak self] in
            guard let self, self.attemptID == attempt else { return }
            switch result {
            case .success(let code):
                self.exchangeCode(code, attempt: attempt)
            case .failure(let error):
                self.finishAttempt()
                if error as? OAuthCallbackError != .cancelled {
                    self.showError(error)
                }
            }
        }
        if let coordinator = transitionCoordinator {
            coordinator.animate(alongsideTransition: nil) { _ in completion() }
        } else {
            completion()
        }
    }
}

extension AuthViewController: WebViewViewControllerDelegate {
    func webViewViewController(_ viewController: WebViewViewController, didAuthenticateWithCode code: String) {
        finishWebView(viewController, result: .success(code))
    }

    func webViewViewControllerDidCancel(_ viewController: WebViewViewController) {
        finishWebView(viewController, result: .failure(OAuthCallbackError.cancelled))
    }

    func webViewViewController(_ viewController: WebViewViewController, didFailWith error: Error) {
        finishWebView(viewController, result: .failure(error))
    }
}
