import Foundation

/// Applies the launch-time age signal policy independently of onboarding and storage.
@MainActor
public final class LaunchAgeAssurance {
    public enum Signal: Sendable {
        case shared(lowerBound: Int?, upperBound: Int?)
        case declined
        case unavailable
    }

    public struct Provider {
        let isRequired: @MainActor () async throws -> Bool
        let request: @MainActor () async throws -> Signal

        public init(
            isRequired: @escaping @MainActor () async throws -> Bool,
            request: @escaping @MainActor () async throws -> Signal
        ) {
            self.isRequired = isRequired
            self.request = request
        }
    }

    enum AgeBand {
        case under13, age13To15, age16To17, adult

        init?(lowerBound: Int?, upperBound: Int?) {
            let youngest = lowerBound ?? 0
            let oldest = upperBound ?? Int.max
            guard youngest >= 0, youngest <= oldest else { return nil }
            let firstBand = Self.band(containing: youngest)
            guard firstBand == Self.band(containing: oldest) else { return nil }
            self = firstBand
        }

        private static func band(containing age: Int) -> Self {
            switch age {
            case ..<13: .under13
            case 13..<16: .age13To15
            case 16..<18: .age16To17
            default: .adult
            }
        }
    }

    private static let completedKey = "cairn.launchAgeAssuranceHandled"
    private let defaults: UserDefaults
    private var checkedThisLaunch = false

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func check(using provider: Provider?) async {
        guard let provider, !checkedThisLaunch, !defaults.bool(forKey: Self.completedKey) else { return }
        // Claim the attempt before suspension. Several Mac windows can activate
        // while the same OS request is still in flight.
        checkedThisLaunch = true

        do {
            guard try await provider.isRequired() else { return }
            switch try await provider.request() {
            case .shared(let lowerBound, let upperBound):
                guard AgeBand(lowerBound: lowerBound, upperBound: upperBound) != nil else { return }
                // Cairn has no identified age-restricted features. A recognized
                // band needs no further processing or retention.
            case .declined:
                break
            case .unavailable:
                return
            }
            defaults.set(true, forKey: Self.completedKey)
        } catch {
            // A technical failure never blocks access. Try on the next launch,
            // without reopening a system sheet during this session.
        }
    }
}
