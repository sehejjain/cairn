import CairnCore
import DeclaredAgeRange
import SwiftUI
#if os(macOS)
import AppKit
private typealias AgeRangeWindow = NSWindow
private typealias AgeRangePresenter = NSWindow
#else
import UIKit
private typealias AgeRangeWindow = UIWindow
private typealias AgeRangePresenter = UIViewController
#endif

struct RequestLaunchAgeRange: ViewModifier {
    let assurance: LaunchAgeAssurance
    let enabled: Bool

    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onChange(of: scenePhase, initial: true) { _, _ in checkIfActive() }
            // A scene can activate before its window is ready for presentation.
            .onReceive(NotificationCenter.default.publisher(for: AgeRangeWindow.didBecomeKeyNotification)) { _ in
                checkIfActive()
            }
    }

    private func checkIfActive() {
        guard #available(iOS 26.4, macOS 26.4, *),
              enabled, scenePhase == .active, Self.activePresenter != nil else { return }
        let provider = LaunchAgeAssurance.Provider(
            isRequired: { try await Self.isAgeRangeRequired() },
            request: {
                guard let presenter = Self.activePresenter else { return .unavailable }
                return try await Self.requestAgeRange(in: presenter)
            }
        )
        Task { await assurance.check(using: provider) }
    }

    private static var activePresenter: AgeRangePresenter? {
        #if os(macOS)
        return NSApplication.shared.keyWindow
        #else
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .filter { $0.activationState == .foregroundActive }
            .compactMap(\.keyWindow)
            .first
        guard var presenter = window?.rootViewController else { return nil }
        while let presented = presenter.presentedViewController, !presented.isBeingDismissed {
            presenter = presented
        }
        return presenter
        #endif
    }

    @available(iOS 26.4, macOS 26.4, *)
    nonisolated private static func isAgeRangeRequired() async throws -> Bool {
        // Read the age-range-specific flag off the main actor. Older SDKs
        // declare AgeRangeService without Sendable conformance.
        try await AgeRangeService.shared.requiredRegulatoryFeatures.contains(.declaredAgeRangeRequired)
    }

    nonisolated private static func requestAgeRange(in presenter: AgeRangePresenter) async throws
        -> LaunchAgeAssurance.Signal {
        // Use the native presenter so the SwiftUI action, which is non-Sendable
        // on older SDKs, never crosses isolation. Return only the local signal.
        do {
            switch try await AgeRangeService.shared.requestAgeRange(ageGates: 13, 16, 18, in: presenter) {
            case .sharing(let range):
                return .shared(lowerBound: range.lowerBound, upperBound: range.upperBound)
            case .declinedSharing:
                return .declined
            @unknown default:
                return .unavailable
            }
        } catch let error as AgeRangeService.Error {
            if #available(iOS 27.0, macOS 27.0, *), error == .declinedOnboarding {
                return .declined
            }
            throw error
        }
    }
}
