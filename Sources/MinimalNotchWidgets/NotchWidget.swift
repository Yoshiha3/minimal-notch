import MinimalNotchCore
import SwiftUI

@MainActor
public protocol NotchWidget: AnyObject {
    var id: String { get }
    var title: String { get }
    var compactItem: NotchCompactItem? { get }
    var onCompactItemChanged: ((NotchCompactItem?) -> Void)? { get set }
    var onNotification: ((NotchNotification) -> Void)? { get set }

    func makeExpandedView() -> AnyView
}
