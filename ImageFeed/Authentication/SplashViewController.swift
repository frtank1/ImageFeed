import UIKit

final class SplashViewController: UIViewController {
    private var tokenStorage = OAuth2TokenStorage.shared
    private var mainViewControllerProvider: () -> UIViewController = {
        UIStoryboard(name: "Main", bundle: nil).instantiateViewController(withIdentifier: "TabBarViewController")
    }
    private var loadProfile: (String, @escaping (Result<Profile, Error>) -> Void) -> Void = { token, completion in
        ProfileService.shared.fetchProfile(token, completion: completion)
    }
    private var loadAvatar: (String) -> Void = { username in
        ProfileImageService.shared.fetchProfileImageURL(username: username) { _ in }
    }
    private var isRouting = false

    func configure(
        tokenStorage: OAuth2TokenStorage,
        mainViewControllerProvider: (() -> UIViewController)? = nil,
        loadProfile: ((String, @escaping (Result<Profile, Error>) -> Void) -> Void)? = nil,
        loadAvatar: ((String) -> Void)? = nil
    ) {
        self.tokenStorage = tokenStorage
        if let mainViewControllerProvider { self.mainViewControllerProvider = mainViewControllerProvider }
        if let loadProfile { self.loadProfile = loadProfile }
        if let loadAvatar { self.loadAvatar = loadAvatar }
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func loadView() {
        let root = UIView()
        root.backgroundColor = UIColor(resource: .ypBlack)
        let logo = UIImageView(image: UIImage(resource: .splashLogo))
        logo.contentMode = .scaleAspectFit
        logo.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(logo)
        NSLayoutConstraint.activate([
            logo.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            logo.centerYAnchor.constraint(equalTo: root.centerYAnchor),
            logo.widthAnchor.constraint(equalToConstant: 75),
            logo.heightAnchor.constraint(equalToConstant: 77.68)
        ])
        view = root
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !isRouting else { return }
        isRouting = true
        start()
    }

    private func start() {
        do {
            guard let token = try tokenStorage.read() else {
                showAuthentication()
                return
            }
            UIBlockingProgressHUD.show()
            loadProfile(token) { [weak self] result in
                UIBlockingProgressHUD.dismiss()
                guard let self, self.viewIfLoaded?.window != nil else { return }
                switch result {
                case .success(let profile):
                    self.loadAvatar(profile.username)
                    self.switchToTabBarController()
                case .failure(let error):
                    if (error as? ProfileServiceError) == .httpStatus(401) {
                        self.signInAgain()
                    } else {
                        self.showRetryAlert()
                    }
                }
            }
        } catch {
            showRetryAlert()
        }
    }

    private func showAuthentication() {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        guard let navigationController = storyboard.instantiateViewController(withIdentifier: "AuthNavigationController") as? UINavigationController,
              let authViewController = navigationController.viewControllers.first as? AuthViewController else { return }
        authViewController.configure(tokenStorage: tokenStorage)
        authViewController.delegate = self
        navigationController.modalPresentationStyle = .fullScreen
        present(navigationController, animated: false)
    }

    private func signInAgain() {
        do {
            try tokenStorage.clear()
            ProfileService.shared.reset()
            ProfileImageService.shared.reset()
            showAuthentication()
        } catch {
            showRetryAlert()
        }
    }

    private func showRetryAlert() {
        let alert = UIAlertController(
            title: "Что-то пошло не так",
            message: "Не удалось загрузить профиль. Попробовать ещё раз?",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Повторить", style: .default) { [weak self] _ in
            self?.start()
        })
        alert.addAction(UIAlertAction(title: "Войти заново", style: .cancel) { [weak self] _ in
            self?.signInAgain()
        })
        present(alert, animated: true)
    }

    private func switchToTabBarController() {
        guard let window = view.window else {
            isRouting = false
            return
        }
        window.rootViewController = mainViewControllerProvider()
        window.makeKeyAndVisible()
    }
}

extension SplashViewController: AuthViewControllerDelegate {
    func didAuthenticate(_ viewController: AuthViewController) {
        dismiss(animated: false) { [weak self] in
            self?.start()
        }
    }
}
