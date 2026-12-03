import AllocatedUnfairLock
import AppKit
import Testing

@testable import DataSource
@testable import Model

struct MenuStoreTests {
    @MainActor @Test
    func settingsButtonTapped() async {
        let callStack = AllocatedUnfairLock(initialState: [String]())
        let sut = MenuStore(.testDependencies(
            nsAppClient: testDependency(of: NSAppClient.self) {
                $0.activate = { value in
                    callStack.withLock { $0.append("activate: \(value)") }
                }
            }
        ))
        let openSettings = OpenSettingsActionWrapper {
            callStack.withLock { $0.append("openSettings") }
        }
        await sut.send(.settingsButtonTapped(openSettings))
        #expect(callStack.withLock(\.self) == [
            "activate: true",
            "openSettings",
        ])
    }

    @MainActor @Test
    func aboutButtonTapped() async {
        let callStack = AllocatedUnfairLock(initialState: [String]())
        let sut = MenuStore(.testDependencies(
            nsAppClient: testDependency(of: NSAppClient.self) {
                $0.activate = { value in
                    callStack.withLock { $0.append("activate: \(value)") }
                }
                $0.orderFrontStandardAboutPanel = { _ in
                    callStack.withLock { $0.append("orderFrontStandardAboutPanel") }
                }
            }
        ))
        await sut.send(.aboutButtonTapped(""))
        #expect(callStack.withLock(\.self) == [
            "activate: true",
            "orderFrontStandardAboutPanel",
        ])
    }

    @MainActor @Test
    func licensesButtonTapped() async {
        let callStack = AllocatedUnfairLock(initialState: [String]())
        let sut = MenuStore(.testDependencies(
            nsAppClient: testDependency(of: NSAppClient.self) {
                $0.activate = { value in
                    callStack.withLock { $0.append("activate: \(value)") }
                }
            }
        ))
        await sut.send(.licensesButtonTapped(.init(action: { id, value in
            callStack.withLock { $0.append("openWindow: \(id), \(value)") }
        })))
        #expect(callStack.withLock(\.self) == [
            "activate: true",
            "openWindow: license, 0"
        ])
    }

    @MainActor @Test
    func quitButtonTapped() async {
        let callStack = AllocatedUnfairLock(initialState: [String]())
        let sut = MenuStore(.testDependencies(
            nsAppClient: testDependency(of: NSAppClient.self) {
                $0.terminate = { _ in
                    callStack.withLock { $0.append("terminate") }
                }
            }
        ))
        await sut.send(.quitButtonTapped)
        #expect(callStack.withLock(\.self) == ["terminate"])
    }

    @MainActor @Test
    func debugSleepButtonTapped() async {
        let callStack = AllocatedUnfairLock(initialState: [String]())
        let sut = MenuStore(.testDependencies(
            nsWorkspaceClient: testDependency(of: NSWorkspaceClient.self) {
                $0.post = { notification, _ in
                    callStack.withLock { $0.append("post: \(notification.rawValue)") }
                }
            }
        ))
        await sut.send(.debugSleepButtonTapped)
        #expect(callStack.withLock(\.self) == ["post: NSWorkspaceWillSleepNotification"])
    }

    @MainActor @Test
    func debugWakeUpButtonTapped() async {
        let callStack = AllocatedUnfairLock(initialState: [String]())
        let sut = MenuStore(.testDependencies(
            nsWorkspaceClient: testDependency(of: NSWorkspaceClient.self) {
                $0.post = { notification, _ in
                    callStack.withLock { $0.append("post: \(notification.rawValue)") }
                }
            }
        ))
        await sut.send(.debugWakeUpButtonTapped)
        #expect(callStack.withLock(\.self) == ["post: NSWorkspaceDidWakeNotification"])
    }
}

final class NSWindowMock: NSWindow {
    let call: (String) -> Void

    override var isReleasedWhenClosed: Bool {
        didSet { call("isReleasedWhenClosed \(isReleasedWhenClosed)")  }
    }

    override var delegate: (any NSWindowDelegate)? {
        didSet { call("delegate") }
    }

    init(call: @escaping (String) -> Void) {
        self.call = call
        super.init(contentRect: .zero, styleMask: [], backing: .buffered, defer: false)
    }

    override func center() {
        call("center")
    }

    override func orderFrontRegardless() {
        call("orderFrontRegardless")
    }
}
