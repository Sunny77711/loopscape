import XCTest
import ServiceManagement
@testable import Loopscape

@MainActor
private final class MockLoginService: LoginItemService {
    var status: SMAppService.Status = .notRegistered
    var registrationStatus: SMAppService.Status = .enabled
    var failure: Error?
    var registerCalls = 0
    var unregisterCalls = 0
    func register() throws {
        registerCalls += 1
        if let failure { throw failure }
        status = registrationStatus
    }
    func unregister() async throws {
        unregisterCalls += 1
        if let failure { throw failure }
        status = .notRegistered
    }
}

final class LoginItemModelTests: XCTestCase {
    @MainActor func testOptInAndDisableUseSystemStatus() async {
        let service = MockLoginService()
        let model = LoginItemModel(service: service, isAppBundle: true)
        XCTAssertFalse(model.isEnabled)
        XCTAssertEqual(service.registerCalls, 0)
        await model.setEnabled(true)
        XCTAssertTrue(model.isEnabled)
        await model.setEnabled(false)
        XCTAssertFalse(model.isEnabled)
        XCTAssertEqual(service.unregisterCalls, 1)
        XCTAssertFalse(model.isUpdating)
    }

    @MainActor func testPendingApprovalDoesNotClaimEnabledOrRegisterAgain() async {
        let service = MockLoginService()
        service.registrationStatus = .requiresApproval
        let model = LoginItemModel(service: service, isAppBundle: true)
        await model.setEnabled(true)
        XCTAssertTrue(model.needsApproval)
        XCTAssertFalse(model.isEnabled)
        await model.setEnabled(true)
        XCTAssertEqual(service.registerCalls, 1)
        await model.setEnabled(false)
        XCTAssertFalse(model.needsApproval)
    }

    @MainActor func testFailedRegistrationKeepsActualState() async {
        let service = MockLoginService()
        service.failure = NSError(domain: "Test", code: 1)
        let model = LoginItemModel(service: service, isAppBundle: true)
        await model.setEnabled(true)
        XCTAssertNotNil(model.error)
        XCTAssertFalse(model.isEnabled)
        XCTAssertFalse(model.isUpdating)
    }

    @MainActor func testFailedUnregistrationKeepsEnabledState() async {
        let service = MockLoginService()
        service.status = .enabled
        service.failure = NSError(domain: "Test", code: 2)
        let model = LoginItemModel(service: service, isAppBundle: true)
        await model.setEnabled(false)
        XCTAssertTrue(model.isEnabled)
        XCTAssertNotNil(model.error)
    }

    @MainActor func testRefreshReflectsExternalChanges() async {
        let service = MockLoginService()
        let model = LoginItemModel(service: service, isAppBundle: true)
        service.status = .enabled
        model.refresh()
        XCTAssertTrue(model.isEnabled)
        service.status = .requiresApproval
        model.refresh()
        XCTAssertTrue(model.needsApproval)
    }

    @MainActor func testCommandLineBuildCannotRegister() async {
        let service = MockLoginService()
        let model = LoginItemModel(service: service, isAppBundle: false)
        await model.setEnabled(true)
        XCTAssertEqual(service.registerCalls, 0)
        XCTAssertFalse(model.isEnabled)
    }
    @MainActor func testDisablingAlreadyUnregisteredItemDoesNotCallService() async {
        let service = MockLoginService()
        service.failure = NSError(domain: "UnexpectedServiceCall", code: 1)
        let model = LoginItemModel(service: service, isAppBundle: true)
        await model.setEnabled(false)
        XCTAssertEqual(service.unregisterCalls, 0)
        XCTAssertNil(model.error)
        XCTAssertFalse(model.isEnabled)
        XCTAssertFalse(model.isUpdating)
    }

}
