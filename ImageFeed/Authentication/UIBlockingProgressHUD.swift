import ProgressHUD
import UIKit

@MainActor
enum UIBlockingProgressHUD {
    static func show() {
        ProgressHUD.animate(interaction: false)
    }

    static func dismiss() {
        ProgressHUD.dismiss()
    }
}
