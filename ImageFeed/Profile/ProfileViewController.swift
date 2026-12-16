import Kingfisher
import UIKit

final class ProfileViewController: UIViewController {
    private let avatarImageView = UIImageView()
    private let nameLabel = UILabel()
    private let loginNameLabel = UILabel()
    private let descriptionLabel = UILabel()
    private let logoutButton = UIButton(type: .custom)

    override var preferredStatusBarStyle: UIStatusBarStyle {
        .lightContent
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(resource: .ypBlack)
        configureViews()
        configureConstraints()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(updateAvatar),
            name: ProfileImageService.didChangeNotification,
            object: nil
        )
        if let profile = ProfileService.shared.profile {
            updateProfileDetails(profile: profile)
        }
        updateAvatar()
    }

    private func configureViews() {
        avatarImageView.contentMode = .scaleAspectFill
        avatarImageView.layer.cornerRadius = 35
        avatarImageView.clipsToBounds = true

        nameLabel.font = .systemFont(ofSize: 23, weight: .semibold)
        nameLabel.textColor = .white
        nameLabel.numberOfLines = 0

        loginNameLabel.font = .systemFont(ofSize: 13)
        loginNameLabel.textColor = UIColor(resource: .ypGray)

        descriptionLabel.font = .systemFont(ofSize: 13)
        descriptionLabel.textColor = .white
        descriptionLabel.numberOfLines = 0

        logoutButton.setImage(UIImage(resource: .logoutButton), for: .normal)
        logoutButton.accessibilityLabel = "Выйти"
        logoutButton.addTarget(self, action: #selector(didTapLogoutButton), for: .touchUpInside)

        for subview in [avatarImageView, nameLabel, loginNameLabel, descriptionLabel, logoutButton] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }
    }

    private func configureConstraints() {
        let safeArea = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            avatarImageView.leadingAnchor.constraint(equalTo: safeArea.leadingAnchor, constant: 16),
            avatarImageView.topAnchor.constraint(equalTo: safeArea.topAnchor, constant: 32),
            avatarImageView.widthAnchor.constraint(equalToConstant: 70),
            avatarImageView.heightAnchor.constraint(equalToConstant: 70),
            nameLabel.leadingAnchor.constraint(equalTo: safeArea.leadingAnchor, constant: 16),
            nameLabel.trailingAnchor.constraint(equalTo: safeArea.trailingAnchor, constant: -16),
            nameLabel.topAnchor.constraint(equalTo: avatarImageView.bottomAnchor, constant: 8),
            loginNameLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            loginNameLabel.trailingAnchor.constraint(equalTo: nameLabel.trailingAnchor),
            loginNameLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 8),
            descriptionLabel.leadingAnchor.constraint(equalTo: nameLabel.leadingAnchor),
            descriptionLabel.trailingAnchor.constraint(equalTo: nameLabel.trailingAnchor),
            descriptionLabel.topAnchor.constraint(equalTo: loginNameLabel.bottomAnchor, constant: 8),
            logoutButton.trailingAnchor.constraint(equalTo: safeArea.trailingAnchor, constant: -16),
            logoutButton.centerYAnchor.constraint(equalTo: avatarImageView.centerYAnchor),
            logoutButton.widthAnchor.constraint(equalToConstant: 44),
            logoutButton.heightAnchor.constraint(equalToConstant: 44)
        ])
    }

    func updateProfileDetails(profile: Profile) {
        nameLabel.text = profile.name
        loginNameLabel.text = profile.loginName
        descriptionLabel.text = profile.bio
    }

    @objc private func updateAvatar() {
        let placeholder = UIImage(systemName: "person.crop.circle.fill")
        avatarImageView.tintColor = UIColor(resource: .ypGray)
        avatarImageView.kf.cancelDownloadTask()
        guard let url = ProfileImageService.shared.avatarURL else {
            avatarImageView.image = placeholder
            return
        }
        avatarImageView.kf.setImage(
            with: url,
            placeholder: placeholder,
            options: [.cacheMemoryOnly, .transition(.fade(0.25))]
        )
    }

    @objc private func didTapLogoutButton() {
        guard presentedViewController == nil else { return }
        let alert = UIAlertController(title: "Пока, пока!", message: "Уверены, что хотите выйти?", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Нет", style: .cancel))
        alert.addAction(UIAlertAction(title: "Да", style: .destructive) { [weak self] _ in
            self?.logout()
        })
        present(alert, animated: true)
    }

    private func logout() {
        guard let window = view.window else { return }
        let splash = SplashViewController()
        logoutButton.isEnabled = false
        avatarImageView.kf.cancelDownloadTask()
        UIBlockingProgressHUD.show()
        ProfileLogoutService.shared.logout { [weak self, weak window] result in
            UIBlockingProgressHUD.dismiss()
            guard let self, let window else { return }
            switch result {
            case .success:
                window.rootViewController = splash
                window.makeKeyAndVisible()
            case .failure:
                self.logoutButton.isEnabled = true
                let alert = UIAlertController(
                    title: "Не удалось выйти",
                    message: "Попробуйте ещё раз.",
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "ОК", style: .default))
                self.present(alert, animated: true)
            }
        }
    }
}
