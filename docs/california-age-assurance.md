# California age assurance

Reviewed December 29, 2026. This records the engineering interpretation and the
checks to complete before releasing the change.

## Requirements and Cairn's implementation

[AB 1043 (2025, Ch. 675)](https://leginfo.legislature.ca.gov/faces/billNavClient.xhtml?bill_id=202520260AB1043)
added the Digital Age Assurance Act. It took effect January 1, 2026 and becomes
operative January 1, 2027. [AB 1856 (2026, Ch. 184)](https://leginfo.legislature.ca.gov/faces/billNavClient.xhtml?bill_id=202520260AB1856)
amends §§ 1798.500–504 effective January 1, 2027. Use the
[current Civil Code §§ 1798.500–505](https://leginfo.legislature.ca.gov/faces/codes_displayText.xhtml?lawCode=CIV&division=3.&title=1.81.9.&part=4.&chapter=&article=)
for the operative requirements.

| Provision | Requirement | Cairn |
| --- | --- | --- |
| §§ 1798.500, 1798.501(a)–(c) | The OS asks the account holder for the primary user's age or birth date at setup and provides a minimal age-bracket signal on request. Covered stores obtain and relay the signal. | The App Store host app is in scope, including Mac. The open-source exclusion is in the OS-provider definition. The bundled widget is a component and has no entitlement or request of its own. Apple supplies the signal. |
| § 1798.501(d)(1), (e) | Request the signal when a covered app has been downloaded and launched on the device. Request it only where required by applicable law. Avoid prompting the user to change their age information. | The host's first active window checks Apple's `declaredAgeRangeRequired` flag and requests the 13, 16, and 18 thresholds only when set. This runs at normal launch regardless of onboarding, app lock, or database recovery. The operating system controls presentation. |
| § 1798.501(d)(2)–(4) | The signal conveys actual knowledge, including specified account and access surfaces. It is the primary age indicator unless clear and convincing internal information takes precedence. Use it for applicable legal duties and limit requests and sharing. | The app recognizes under 13, 13–15, 16–17, and 18+. A range spanning bands is treated as unavailable. Cairn has no developer-hosted account, age input, or known conflicting age source. The response is discarded after the local check. Only an age-independent Boolean is kept in app preferences. |
| § 1798.502 | For devices set up before Jan 1, 2027, the OS must offer a way to provide the information before July 1, 2027. For pre-2027 downloads of apps last updated on or after Jan 1, 2026, the developer must request the signal before July 1, 2027 if it has yet to do so. | Cairn 1.9.0 was updated in December 2026. A returning user runs the same check on the first launch of the new build. Confirm Apple's legacy-account rollout and how to handle users who do not update or launch before the deadline. |
| §§ 1798.503, 1798.504 | The California Attorney General can seek an injunction and up to $2,500 per affected child per negligent violation or $7,500 per intentional violation. The amended law provides limited good-faith protection for erroneous signals or OS conduct, taking technical limits and outages into account. A compliant developer does not need to request the signal at every login. | Unsupported or ineligible users see no Cairn prompt. Request errors and unavailable results retry at a subsequent cold launch. A usable result or an explicit decline completes the local request. Multiple windows and foreground transitions do not repeat it in the same process. |

## Scope of the age policy

- The [U.S. App Store listing](https://apps.apple.com/us/app/cairn-finance/id6811952742)
  shows a **4+** rating, **Data Not Collected**, and iOS, iPadOS and macOS 26.0
  minimums. It also lists iOS-app compatibility with Apple Vision. Apple lists
  California automatic sharing for **iOS, iPadOS and macOS 27.3+**, for Apple
  Accounts created **on or after January 1, 2027**. New Apple Accounts for
  California users under 18 require parent or guardian age confirmation.
  Apple's regional guidance gives no automatic-sharing date for legacy
  California Apple Accounts and does not list visionOS for California.
  Check these gaps with Apple and counsel before shipping. The broader
  regulatory-features API is available from 26.4. An older OS can run Cairn
  and its documented platform eligibility determines whether a request runs.
  [Apple regional guidance](https://developer.apple.com/support/age-assurance/).
- Cairn has local manual entry and CSV import, user-authorized read-only
  SimpleFIN and FinanceKit connections, and optional syncing to the user's
  own private CloudKit database. It does not open financial accounts, extend
  credit, make trades, move money, or operate a social feed. Review of the
  repository found no separate Cairn account terms or stated minimum user
  age. Verify the live license agreement and vendor terms with the account
  owner. Third-party account eligibility remains with the service, including
  Apple Wallet's existing authorization and Apple Card Family and Apple Cash
  Family eligibility. [Cairn privacy policy](privacy-policy.md),
  [FinanceKit](https://developer.apple.com/financekit/),
  [Apple Card Family](https://support.apple.com/en-us/109303),
  [Apple Cash Family](https://support.apple.com/en-us/105010).
- The Act supplies age information for duties under applicable law. The
  current product evidence does not establish an age-based feature
  restriction. The request has no effect on access to local or connected
  features. COPPA's actual-knowledge analysis depends on online collection
  of personal information from children under 13, including collection on
  the operator's behalf. Cairn has no developer backend, ads, or analytics.
  Confirm the optional CloudKit and SimpleFIN flows and support practices
  with counsel before relying on this assessment.
  [FTC COPPA guidance](https://www.ftc.gov/business-guidance/resources/complying-coppa-frequently-asked-questions).
- Confirm whether the operator meets California's CCPA or Age-Appropriate
  Design Code coverage criteria and check current injunctions. Cairn's
  flows show no sale, cross-context advertising, or addictive social or
  media feed. Counsel should also assess financial data obligations for
  read-only aggregation and partner terms. No reviewed provision establishes an
  age gate for this budgeting workflow. Reassess if the app adds developer-
  hosted accounts, tracking, child-directed features, financial products,
  or data sharing.
  [California DOJ CCPA guidance](https://www.oag.ca.gov/privacy/ccpa),
  [Age-Appropriate Design Code litigation](https://cdn.ca9.uscourts.gov/datastore/opinions/2026/03/12/25-2366.pdf),
  [FTC Safeguards Rule](https://www.ftc.gov/business-guidance/resources/ftc-safeguards-rule-what-your-business-needs-know).
- Check Texas before releasing to the U.S. storefront. Texas Business and
  Commerce Code §§ 121.051–055 covers apps made available to users in Texas.
  It addresses ratings, verification of age and minor consent using store
  information, and notice for significant changes. A federal appeals
  court stayed the injunction against enforcement, and the Supreme Court
  left the stay in place. Apple lists iOS/iPadOS 27.4+ for automatic Texas
  age sharing and describes the new-account consent flow. This change
  handles an age request when Apple's requirement flag is set. It does not
  implement the separate verification of consent. Confirm current court
  status, Cairn's Texas availability, and whether the planned privacy policy
  update requires notice or consent.
  [Texas statute](https://tcss.legis.texas.gov/resources/BC/htm/BC.121.v3.htm),
  [Fifth Circuit stay](https://www.ca5.uscourts.gov/opinions/pub/26/26-50001-CV0.pdf),
  [Supreme Court docket](https://www.supremecourt.gov/search.aspx?filename=/docket/docketfiles/html/public/25a1390.html),
  [Apple regional guidance](https://developer.apple.com/support/age-assurance/).
- Cairn also appears in the Brazilian App Store. Brazil's age-assurance
  obligations turn on the audience and features. ANPD has announced a March
  17, 2027 adaptation date. Confirm whether Cairn is likely to be accessed
  by children under the applicable criteria and whether any of its
  features qualify as age-inappropriate. Review other storefronts against
  their own applicability tests and rollout dates.
  [Brazil App Store listing](https://apps.apple.com/br/app/cairn-finance/id6811952742),
  [Brazil ANPD guidance](https://www.gov.br/anpd/pt-br/assuntos/noticias/anpd-publica-guia-sobre-mecanismos-de-afericao-de-idade-e-estende-prazo-para-plataformas-se-adaptarem-a-implantacao-dessas-solucoes/anpd-publishs-guidelines-age-assurance-mechanisms-extends-deadline).

## Release validation

1. Confirm Declared Age Range on the registered Cairn App ID and refresh any
   development/distribution profiles that need the capability. Verify
   `com.apple.developer.declared-age-range = true` in the signed iOS and macOS app
   entitlements with `codesign -d --entitlements :- <bundle>`. Confirm whether
   existing profiles already authorize it. The host entitlement comes from
   the two files in `Config` via `project.yml`. Use Xcode 27.3 or later for the
   California device validation. [Apple entitlement](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.declared-age-range),
   [Enable app capabilities](https://developer.apple.com/help/account/identifiers/enable-app-capabilities/).
2. On an iPhone or iPad running 27.3+, use a development-signed build, a test
   iCloud account and Developer Mode. In **Settings → Developer → Sandbox Apple
   Account → Manage → Age Assurance**, select the four age ranges with synthetic
   accounts and no linked banks. Use separate fresh installations for each
   scenario so the local completion flag starts empty. Use a debugger
   breakpoint on the adapter to confirm Apple's required flag and the returned
   bounds `nil/12`, `13/15`, `16/17`, and `18/nil`. Confirm that onboarding
   and local budgeting remain available, and relaunch after completion to
   confirm the request does not repeat. If the sandbox preset supplies a
   band without setting the regulatory flag, confirm the flag independently
   with Apple using a test account eligible for the California rollout.
   [Apple sandbox guide](https://developer.apple.com/documentation/storekit/testing-age-assurance-in-sandbox).
3. Verify the real flag and response on signed macOS 27.3+ as well. Apple
   documents `isEligibleForAgeFeatures` as returning false on Mac, so Cairn
   reads `requiredRegulatoryFeatures` directly. Confirm the behavior for
   California test accounts created before and on or after January 1, 2027.
   Apple's publicly documented sandbox steps cover iPhone and iPad. Confirm
   a supported Mac test setup with Apple if needed. Confirm behavior on an
   ineligible account, an older OS, an unavailable account, and after
   disconnecting and restoring connectivity. A failed check should leave
   local use available and retry on cold launch. Also check a preexisting
   local-only installation by completing onboarding on the previous build
   before updating it in place. [Declared Age Range integration](https://developer.apple.com/documentation/declaredagerange/requesting-people-share-their-age-range-with-your-app).
4. Review Mac reinstall and primary Apple Account replacement behavior with
   Apple. The completion marker is scoped to the app preferences for the
   operating-system user. Cairn has no Apple Account identifier and does
   not detect identity changes. On Mac, app preferences can survive
   reinstall. Review this and Apple's legacy/older-platform coverage
   before treating the rollout as complete.
5. Confirm the App Store age rating, store regions, privacy label, and
   hosted policy during release review. This implementation transmits no
   response off device and introduces no new category of app collection.
   The existing privacy manifest declares app-local UserDefaults access.
   Review the sensitivity of any future data flow separately.
   [Apple App Privacy Details](https://developer.apple.com/app-store/app-privacy-details/).
