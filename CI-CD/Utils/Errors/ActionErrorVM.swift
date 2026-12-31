import Foundation

@Observable
final class ActionErrorVM {
    var isPresented = false
    private(set) var title = ""
    private(set) var message = ""

    func present(_ title: String, message: String) {
        self.title = title
        self.message = message
        isPresented = true
    }
}
