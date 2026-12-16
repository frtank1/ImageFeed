import UIKit

final class TabBarController: UITabBarController {
    override var childForStatusBarStyle: UIViewController? {
        selectedViewController
    }

    override func awakeFromNib() {
        super.awakeFromNib()
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        viewControllers = [
            storyboard.instantiateViewController(withIdentifier: "ImagesListViewController"),
            ProfileViewController()
        ]
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(resource: .ypBlack)
        appearance.shadowColor = .clear
        tabBar.standardAppearance = appearance
        tabBar.scrollEdgeAppearance = appearance
        tabBar.tintColor = .white
        tabBar.unselectedItemTintColor = UIColor(resource: .ypGray)

        guard let controllers = viewControllers, controllers.count == 2 else { return }
        controllers[0].tabBarItem = UITabBarItem(
            title: nil,
            image: UIImage(resource: .tabFeed).withRenderingMode(.alwaysOriginal),
            selectedImage: UIImage(resource: .tabFeedSelected).withRenderingMode(.alwaysOriginal)
        )
        controllers[0].tabBarItem.accessibilityLabel = "Лента"
        controllers[1].tabBarItem = UITabBarItem(
            title: nil,
            image: UIImage(resource: .tabProfile).withRenderingMode(.alwaysOriginal),
            selectedImage: UIImage(resource: .tabProfileSelected).withRenderingMode(.alwaysOriginal)
        )
        controllers[1].tabBarItem.accessibilityLabel = "Профиль"
        for controller in controllers {
            controller.tabBarItem.imageInsets = UIEdgeInsets(top: 6, left: 0, bottom: -6, right: 0)
        }
    }
}
