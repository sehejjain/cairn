import Foundation
import Testing
@testable import CairnCore

@MainActor
struct LaunchAgeAssuranceTests {
    @Test func mapsAppleSandboxBands() {
        #expect(LaunchAgeAssurance.AgeBand(lowerBound: nil, upperBound: 12) == .under13)
        #expect(LaunchAgeAssurance.AgeBand(lowerBound: 13, upperBound: 15) == .age13To15)
        #expect(LaunchAgeAssurance.AgeBand(lowerBound: 16, upperBound: 17) == .age16To17)
        #expect(LaunchAgeAssurance.AgeBand(lowerBound: 18, upperBound: nil) == .adult)
    }

    @Test func ambiguousBoundsAreUnknown() {
        #expect(LaunchAgeAssurance.AgeBand(lowerBound: nil, upperBound: nil) == nil)
        #expect(LaunchAgeAssurance.AgeBand(lowerBound: 13, upperBound: 17) == nil)
        #expect(LaunchAgeAssurance.AgeBand(lowerBound: 18, upperBound: 17) == nil)
        #expect(LaunchAgeAssurance.AgeBand(lowerBound: -1, upperBound: 12) == nil)
    }

    @Test func unsupportedOSAndIneligibleRegionDoNotRequest() async throws {
        let (defaults, name) = try isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let service = Stub()
        let oldOS = LaunchAgeAssurance(defaults: defaults)
        await oldOS.check(using: nil)
        #expect(defaults.persistentDomain(forName: name)?.isEmpty ?? true)

        service.required = false
        let ineligible = LaunchAgeAssurance(defaults: defaults)
        await ineligible.check(using: service.provider)
        #expect(service.eligibilityChecks == 1)
        #expect(service.requests == 0)
        #expect(defaults.persistentDomain(forName: name)?.isEmpty ?? true)

        // Eligibility can change after an OS or account update.
        service.required = true
        await LaunchAgeAssurance(defaults: defaults).check(using: service.provider)
        #expect(service.requests == 1)
    }

    @Test(arguments: [false, true])
    func handlesNewAndExistingInstalls(onboarded: Bool) async throws {
        let (defaults, name) = try isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(onboarded, forKey: "cairn.onboardingComplete")
        let service = Stub()
        let launch = LaunchAgeAssurance(defaults: defaults)
        await launch.check(using: service.provider)
        await launch.check(using: service.provider)
        await LaunchAgeAssurance(defaults: defaults).check(using: service.provider)
        #expect(service.eligibilityChecks == 1)
        #expect(service.requests == 1)
        #expect(defaults.persistentDomain(forName: name) as? [String: Bool] == [
            "cairn.onboardingComplete": onboarded,
            "cairn.launchAgeAssuranceHandled": true
        ])
    }

    @Test func declineIsHandledAcrossLaunches() async throws {
        let (defaults, name) = try isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let service = Stub()
        service.signal = .declined
        await LaunchAgeAssurance(defaults: defaults).check(using: service.provider)
        await LaunchAgeAssurance(defaults: defaults).check(using: service.provider)
        #expect(service.requests == 1)
        #expect(defaults.persistentDomain(forName: name) as? [String: Bool] == [
            "cairn.launchAgeAssuranceHandled": true
        ])
    }

    @Test func technicalFailuresAndAmbiguousSignalsRetryOnLaterLaunch() async throws {
        let (defaults, name) = try isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let service = Stub()
        service.eligibilityError = true
        await LaunchAgeAssurance(defaults: defaults).check(using: service.provider)
        #expect(service.requests == 0)

        service.eligibilityError = false
        service.requestError = true
        let failed = LaunchAgeAssurance(defaults: defaults)
        await failed.check(using: service.provider)
        await failed.check(using: service.provider)
        #expect(service.requests == 1)

        service.requestError = false
        service.signal = .unavailable
        await LaunchAgeAssurance(defaults: defaults).check(using: service.provider)
        service.signal = .shared(lowerBound: nil, upperBound: nil)
        await LaunchAgeAssurance(defaults: defaults).check(using: service.provider)
        #expect(defaults.persistentDomain(forName: name)?.isEmpty ?? true)

        service.signal = .shared(lowerBound: 16, upperBound: 17)
        await LaunchAgeAssurance(defaults: defaults).check(using: service.provider)
        await LaunchAgeAssurance(defaults: defaults).check(using: service.provider)
        #expect(service.requests == 4)
    }

    @Test func overlappingWindowsShareOneRequest() async throws {
        let (defaults, name) = try isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let launch = LaunchAgeAssurance(defaults: defaults)
        let service = Stub()
        let provider = LaunchAgeAssurance.Provider(
            isRequired: {
                await launch.check(using: service.provider)
                return true
            },
            request: service.provider.request
        )
        await launch.check(using: provider)
        #expect(service.eligibilityChecks == 0)
        #expect(service.requests == 1)
    }

    private func isolatedDefaults() throws -> (UserDefaults, String) {
        let name = "CairnTests.AgeAssurance.\(UUID().uuidString)"
        return (try #require(UserDefaults(suiteName: name)), name)
    }

    @MainActor
    private final class Stub {
        var required = true
        var eligibilityError = false
        var requestError = false
        var signal = LaunchAgeAssurance.Signal.shared(lowerBound: nil, upperBound: 12)
        private(set) var eligibilityChecks = 0
        private(set) var requests = 0

        var provider: LaunchAgeAssurance.Provider {
            .init(
                isRequired: {
                    self.eligibilityChecks += 1
                    if self.eligibilityError { throw TestError.offline }
                    return self.required
                },
                request: {
                    self.requests += 1
                    if self.requestError { throw TestError.offline }
                    return self.signal
                }
            )
        }
    }

    private enum TestError: Error { case offline }
}
