import CairnCore
import DeclaredAgeRange
import SwiftUI

struct RequestLaunchAgeRange: ViewModifier {
    let assurance: LaunchAgeAssurance
    let enabled: Bool

    @Environment(\.requestAgeRange) private var requestAgeRange
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content.onChange(of: scenePhase, initial: true) { _, phase in
            guard enabled, phase == .active, let provider else { return }
            Task { await assurance.check(using: provider) }
        }
    }

    private var provider: LaunchAgeAssurance.Provider? {
        guard #available(iOS 26.4, macOS 26.4, *) else { return nil }
        return LaunchAgeAssurance.Provider(
            isRequired: { try await Self.isAgeRangeRequired() },
            request: {
                do {
                    switch try await requestAgeRange(ageGates: 13, 16, 18) {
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
        )
    }

    @available(iOS 26.4, macOS 26.4, *)
    nonisolated private static func isAgeRangeRequired() async throws -> Bool {
        // Read the age-range-specific flag off the main actor. Older SDKs
        // declare AgeRangeService without Sendable conformance.
        try await AgeRangeService.shared.requiredRegulatoryFeatures.contains(.declaredAgeRangeRequired)
    }
}
