# Building, installing, debugging and shipping a GPU-heavy iPad projection-mapping app with only a Windows 10 laptop and an M1 iPad Air (no Mac) — state as of 16 November 2026

Research date: 2026-11-16. Tags used below:
- **[BK]** = researcher background knowledge, NOT verified this session. Only appears under "Inferences" or "Gaps".
- **[OCT]** = fact inherited from the October 2026 note (`mapiko/.../crossplatform_architecture.md`), source link carried over but not re-fetched this session.
- "third-party" = a blog/vendor/tracker page, not the primary vendor document.

**Premise correction the report writer must know:** the brief says "iPadOS 26.x, Xcode 26.x". Search results this session consistently show that the *current* releases in November 2026 are **iPadOS 27.2.x, macOS 27 "Golden Gate", Xcode 27 and Swift 6.4** (released September 2026). The iPad Air 5 (M1) is on Apple's iPadOS 27 list. Sources are in Q1 and Q3.

---

## Q1. Building a native Swift/Metal app in the cloud, and doing signing/provisioning with no Mac

### Takeaway
Fully possible and now routine: a macOS CI runner (GitHub Actions, Codemagic) compiles, signs and uploads to TestFlight, and the certificate/profile chain can be created from Windows with openssl or the App Store Connect API. The costs are small (US$0 on a public repo; roughly 190 free macOS minutes a month on a private one). The real price is the loop time, about 6 minutes of CI per build plus TestFlight processing, and no interactive debugger. Xcode Cloud is the one service that appears to need a Mac once.

### Cited Findings

**GitHub Actions**
- Per-minute rates on GitHub's own pricing reference: standard macOS runner (3- or 4-core, M1 or Intel) US$0.062; 12-core macOS US$0.077; 5-core M2 Pro US$0.102; Linux 2-core US$0.006; Windows 2-core US$0.010. Each job is rounded up to a whole minute — [GitHub Docs: Actions runner pricing](https://docs.github.com/en/billing/reference/actions-runner-pricing)
- Third-party trackers (latest check against GitHub's docs dated 13 Nov 2026): the January 2026 repricing lowered macOS from US$0.080 to US$0.062 and replaced the old 1x/2x/10x multiplier with flat per-runner prices; included monthly allowance for private repos is 2,000 minutes on Free and 3,000 on Pro/Team, expressed as about US$12 of value on Free; standard runners on public repositories are not billed — [trimci.com](https://trimci.com/learn/github-actions-billing-explained/); [cicdpipelinecost.com](https://cicdpipelinecost.com/github-actions-pricing)
- `macos-latest` now maps to the macOS 26 arm64 image. That image carries only the Xcode 26.x line (26.0.1 through 26.6 in a mid-July table). Xcode 27 lives on a separate image selected with `runs-on: xcode-27`, arm64 only, generally available since 15 Oct 2026 and based on macOS 27 — [runner-images issue #14167](https://github.com/actions/runner-images/issues/14167); [runner-images issue #14404](https://github.com/actions/runner-images/issues/14404); [GitHub Changelog 2026-10-15](https://github.blog/changelog/2026-10-15-xcode-27-runner-image-generally-available/)
- First-hand report (Kotlin Multiplatform app, Windows laptop, Nov 2026): about six minutes per TestFlight run; 54 macOS runner minutes cost just over US$3 of included credit on day one; signing used an App Store Connect API key stored as a secret with cloud-managed signing on the runner — [dev.to/nesimrazon](https://dev.to/nesimrazon/shipping-an-iphone-app-without-a-mac-kotlin-multiplatform-a-cloud-mac-and-testflight-2jgc)
- First-hand report (app "Citolex", Aug 2026): whole build, sign and TestFlight pipeline on GitHub's free macOS runners with no Mac. Pain points listed: certificate/profile mismatch after regenerating a certificate; profile names and bundle IDs must match exactly; a reused build number is silently rejected by App Store Connect while CI shows green; Export Compliance and App Privacy answers block TestFlight. The author still recommends buying a Mac for multi-year iOS work — [dev.to/maclessdev](https://dev.to/maclessdev/how-to-build-and-ship-an-ios-app-without-a-mac-17o5)

**Codemagic, Xcode Cloud, others**
- Codemagic personal accounts: 500 free Mac mini M2 build minutes a month, then US$0.095/min (M2) or US$0.114/min (M4); free tier is one user, one concurrent build, 120-minute timeout. Figures come from Codemagic's GitHub Marketplace listing and trackers checked Oct 2026, not from codemagic.io/pricing directly — [GitHub Marketplace: Codemagic](https://github.com/marketplace/codemagic-ci-cd); [appforshare.io](https://appforshare.io/blog/codemagic-pricing-2026)
- Xcode Cloud: 25 compute hours a month are included in the Apple Developer Program; paid tiers start at US$99.99/month for 250 hours — [Apple: Xcode Cloud](https://developer.apple.com/xcode-cloud/); [Apple: membership details](https://developer.apple.com/programs/whats-included/)
- Two 2026 guides state that Xcode Cloud cannot be onboarded from a browser: the first workflow has to be created from Xcode on a Mac (Product > Xcode Cloud > Create Workflow); after that, workflows and builds can be managed in App Store Connect on the web. This is second-hand; no Apple page was fetched — [choicely.com](https://www.choicely.com/blog/publish-ios-app-without-a-mac); [superapp.dev](https://superapp.dev/blog/how-to-publish-app-in-app-store-without-mac)
- Unity Build Automation: 100 free Mac build minutes a month, then US$0.07/min on a standard Mac (vendor page citing Unity's DevOps charges article, effective 1 Mar 2026) — [macrun.dev](https://macrun.dev/guides/unity-ios-build-without-mac)
- Expo EAS Build: free plan is 15 iOS builds a month in a low-priority queue with a 45-minute timeout (peak waits can exceed 90 minutes); Starter US$19/month with US$45 build credit; iOS overage about US$2 per medium build (trackers checked 4 Nov 2026) — [appforshare.io EAS](https://appforshare.io/blog/eas-build-pricing-2026); [cadrant.ai](https://cadrant.ai/blog/eas-build)

**Signing and provisioning without a Mac**
- Manual route on Windows/Linux: `openssl genrsa` + `openssl req -new` for the key and CSR, upload the CSR in the developer portal to get a `.cer`, convert DER to PEM, then `openssl pkcs12 -export` (with `-legacy`) to make the `.p12`; create the provisioning profile in the portal and store both as CI secrets — [capgo.app](https://capgo.app/blog/ios-certificates-and-provisioning-profiles-explained/)
- API route: `POST /v1/certificates` on the App Store Connect API accepts a locally generated CSR (`csrContent`, `certificateType: DISTRIBUTION`); one developer drives it from a Python script on Windows and reports 21 apps shipped with no Mac. The `.p12` must use legacy 3DES + SHA-1, because an AES-256 file fails in macOS `security import` with a misleading wrong-password error — [tensorust.com](https://tensorust.com/articles/build-ios-app-on-windows/)
- fastlane match with an App Store Connect API key: certificates and profiles are generated on the first CI run (or on any machine with Ruby) and stored encrypted in a private git repo; the `.p8` key can be downloaded from Apple only once — [ucodice.com](https://ucodice.com/blog/how-to-create-ipa-for-ios-device-without-macbook-or-xcode)

**Local building on Windows without CI: xtool (experimental)**
- xtool is an MIT-licensed, Swift-written CLI described as a "cross-platform (Linux/WSL/macOS)" Xcode replacement: it builds a SwiftPM package into an iOS app, signs it, installs it on a device and talks to Apple Developer Services. Windows support means running inside WSL — [xtool-org/xtool](https://github.com/xtool-org/xtool); [topzeedev.com (18 Oct 2026)](https://topzeedev.com/blog/mobile-development/xtool-build-iphone-apps-without-a-mac/)
- The iOS SDK ships only inside Xcode, so setup needs a one-time manual download of `Xcode.xip` from Apple (free Apple ID). OSNews flagged a likely licence conflict, because Apple's agreement restricts Xcode and the SDK to Apple hardware — [topzeedev.com](https://topzeedev.com/blog/mobile-development/xtool-build-iphone-apps-without-a-mac/); [OSNews](https://www.osnews.com/story/142331/xtool-cross-platform-xcode-replacement-for-linux-windows-and-macos/)
- Most complete public verification (the `omarchy-apple-dev` kit, Arch Linux): SwiftUI build verified 2026-10-03 with Swift 6.4.0, xtool 1.20.1 and the Xcode 27.0 SDK; device install and LLDB debugging verified 2026-09-09 on an older tool set and not re-run; builds made entirely on Linux showed as "VALID" in App Store Connect for a demo app and NetNewsWire; App Store review not attempted. The kit adds Linux stand-ins for `actool`, `ibtool`, `xcstringstool` and `momc`. Its page does not mention a Metal shader compiler or `.metal` files, and does not mention WSL — [joshuaswarren/omarchy-apple-dev](https://github.com/joshuaswarren/omarchy-apple-dev)
- Windows-specific evidence is thinner. A fork (`xtool-flutter`, marked experimental) documents Windows 10/11 + WSL2 + Ubuntu 24.04, about 60 GB free disk, a free Apple ID and the Xcode `.xip`. It reports that USB/IP passthrough stalls during uploads, so it relays Apple's Windows USB driver into WSL instead. One end-to-end success is reported (Flutter app, iPhone on iOS 27). No App Store upload — [TopalliAlesjo/xtool-flutter](https://github.com/TopalliAlesjo/xtool-flutter)
- Reported weaknesses: free accounts must use password login, which relies on private Apple APIs and broke repeatedly in October 2026; one project abandoned xtool for free GitHub macOS runners partly because xtool had no App Store upload step — [reviewramble.com](https://www.reviewramble.com/github-repos/xtool); [chmabapos PR #667](https://github.com/somvannda/chmabapos/pull/667)

**Compiling Metal shaders on Windows**
- Apple publishes "Metal Developer Tools for Windows": a Windows-hosted Metal compiler, `metallib` generator and texture converter for building shader assets for iOS, macOS and tvOS; the download sits behind an Apple account sign-in — [Apple: Metal Developer Tools](https://developer.apple.com/metal/tools/)
- Epic documents using this Windows Metal shader compiler for iOS builds and pins Unreal Engine 5.7 to tools version 5.3 — [Epic: Windows Metal Shader Compiler for iOS](https://dev.epicgames.com/documentation/en-us/unreal-engine/using-the-windows-metal-shader-compiler-for-ios-in-unreal-engine)

**Platform versions (Nov 2026)**
- WWDC 2026 (8 June) introduced iPadOS 27 and Xcode 27; Xcode 27 stays a Mac app, ships with Swift 6.4, and is Apple-silicon only. No recap mentions Xcode for iPad or a new Swift Playground release — [Michael Tsai: Xcode 27 Announced](https://mjtsai.com/blog/2026/06/09/xcode-27-announced/); [MacRumors WWDC 2026 recap](https://www.macrumors.com/2026/06/08/wwdc-2026-recap/)
- The iPad Air (5th generation) is on Apple's list of iPadOS 27 models — [Apple Support: iPad models compatible with iPadOS 27](https://support.apple.com/guide/ipad/ipad-models-compatible-with-ipados-27-ipad213a25b2/ipados)

### Inferences
- Free-tier arithmetic for a private repo: US$12 of included value ÷ US$0.062 ≈ 193 macOS minutes a month, which is about 32 builds at 6 minutes each. Extra builds cost about US$0.37 each. A public repo makes standard macOS minutes free, which fits an open-core strategy but exposes the source. Codemagic's 500 M2 minutes are about 80 builds at the same build length.
- Realistic turnaround for "edit on Windows, see it on the iPad" through CI + TestFlight is 10 to 25 minutes (6 minutes CI in the one measured report, plus App Store Connect processing, plus the TestFlight update on the iPad). Only the 6-minute figure is sourced; the rest is an estimate.
- Shape the app as a **SwiftPM package** (the `.swiftpm` / `iOSApplication` layout) from day one. That single source layout can be built by three toolchains: Xcode on a CI runner (via a generated or thin `.xcodeproj`), xtool in WSL2, and Swift Playground on the iPad. It keeps every escape route open.
- xtool in WSL2 is the only way found to get compiler errors against the real iOS SDK on the Windows laptop itself, which matters a great deal for an AI coding agent: without it, the agent writes Swift blind and learns about compile errors 6+ minutes later from CI. Treat it as an optional accelerator, not the foundation: it is a licence grey area, relies on private Apple APIs, and its Windows path has one documented success.
- Shaders: either compile MSL at runtime from source strings (`MTLDevice.makeLibrary(source:)` [BK]) or precompile a `.metallib` on Windows with Apple's official Windows tools and ship it as a resource. Both avoid depending on a `.metal` build step that xtool and Swift Playground may not support.
- Pin CI to the image that matches the SDK Apple currently requires for uploads; right now that means choosing deliberately between `macos-26` (Xcode 26.x) and `xcode-27`.

### Gaps
- Whether the App Store Connect API can create the first Xcode Cloud product/workflow with no Xcode at all was not answered by any source.
- Bitrise pricing and free tier were not researched.
- xtool's own documentation site returned an empty page; its official statement on free vs paid accounts, entitlements, resources and `.metal` handling is unverified.
- Whether `usbipd-win` + xtool works reliably for a native Swift app on **Windows 10** (build 19045) with an iPad on iPadOS 27 is unverified; the only Windows report used a custom relay.
- Current version and licence text of Metal Developer Tools for Windows (a third-party listing says 6.2) are unconfirmed.
- App Store Connect processing time for TestFlight builds was not measured by any source found.

---

## Q2. Getting the build onto the iPad: TestFlight, free sideloading from Windows, Developer Mode

### Takeaway
There are two workable channels. TestFlight (needs the US$99/year program) is the robust one: internal builds need no review and last 90 days. Free sideloading from Windows with Sideloadly works with unsigned IPAs built on CI, but is limited to 7 days and 3 apps, and in autumn 2026 free Apple IDs suffered sign-in breakage and "banned provisioning profile" soft-bans. Paying the US$99 is the single cheapest reliability upgrade in this whole project.

### Cited Findings

**Apple Developer Program**
- Membership is US$99 per membership year, for individuals or organisations — [Apple Developer Program](https://developer.apple.com/programs/)
- Third-party guides say the fee is the same for individuals and organisations and is converted into local currency at payment from a US$99 base; a Spanish-language guide for Mexico/Colombia also gives 99 USD. No source gave an MXN figure — [devoria.fr (checked 7 Nov 2026)](https://devoria.fr/en/blog/apple-developer-account-cost-free-or-99); [appconsol.com](https://www.appconsol.com/blog/cuenta-desarrollador-apple)

**TestFlight**
- Internal testers: up to 100 App Store Connect users on the team, no Beta App Review, installable as soon as processing finishes. External testers: up to 10,000, first build of a version must pass Beta App Review. Builds expire 90 days after upload for both groups and cannot be extended; the workaround is uploading a new build number. These points come from third-party guides that say they checked Apple's pages (one on 21 Oct 2026) — [ptkd.com](https://ptkd.com/journal/testflight-internal-vs-external-review); [newly.app](https://newly.app/guides/ios-testflight)

**Free sideloading from Windows**
- Sideloadly (official site): current build v0.71.0, lists compatibility from iOS 7 through 27+, runs on Windows 7 or later. Free Apple ID limits per its FAQ: signatures last 7 days (auto-refresh available), at most 3 sideloaded apps per device, and 10 new App IDs per 7 days. A paid developer account gives one-year validity — [sideloadly.io](https://sideloadly.io/index.html); [Sideloadly FAQ](https://sideloadly.io/faq.html)
- Unsigned-IPA pattern, shown in several 2026 repositories: build on a GitHub macOS runner with `CODE_SIGNING_ALLOWED=NO` and `CODE_SIGNING_REQUIRED=NO`, zip the `.app` into a `Payload` folder as an `.ipa`, download the artifact on Windows, and let Sideloadly sign and install it with a free Apple ID over USB. Device prerequisites: Developer Mode on (with a reboot) and a Trust tap under VPN & Device Management — [ChildrensManorParent PR #2](https://github.com/v4npro/ChildrensManorParent/pull/2); [kacpER00000/ios-app-test](https://github.com/kacpER00000/ios-app-test)
- A free account cannot use Push, iCloud or App Groups — [paperback PR #921](https://github.com/trypsynth/paperback/pull/921)
- AltStore Classic 2.3.1 (21 Oct 2026) added experimental bundle-ID randomisation aimed at "provisioning profile is banned" errors; AltStore 2.3 (14 Sep 2026) added computer-free sideloading via "Remote AltServer". The latest Windows AltServer entry visible in the official notes is 1.7.4 (24 Mar 2026) — [AltStore release notes](https://faq.altstore.io/release-notes/altstore); [AltServer release notes](https://faq.altstore.io/release-notes/altserver)
- Autumn 2026 instability: error 0xe8008024 ("banned provisioning profile") blocks some free Apple IDs across AltStore, SideStore and Sideloadly; SideStore developers attribute it to soft-bans of free developer teams; a fresh throwaway Apple ID is the current workaround. AltServer lost Apple ID sign-in around 5 Sep 2026 and the Windows fix trailed the macOS one — [onejailbreak.com](https://onejailbreak.com/blog/free-apple-ids-hit-banned-provisioning-profile-error/); [awesome-ios-sideloading research notes (25 Oct 2026)](https://github.com/lgg/awesome-ios-sideloading/blob/master/RESEARCH_NOTES.md)
- A September 2026 guide blames Apple's sign-in server changes, more than the tools, for sideloading breakage on new iOS versions — [builds.io](https://builds.io/blog/technologies/ios-technologies/ios-27-beta-sideloading-broken-fix/)

### Inferences
- With the paid program, Sideloadly (or xtool) plus a **development** certificate gives a one-year signature and a faster path than TestFlight for day-to-day builds: CI produces the IPA, the laptop installs it over USB in seconds, and TestFlight is kept for milestone builds and for show-critical installs.
- For a show, never rely on a 7-day free signature. An expired signature means the app will not launch, and re-signing needs the laptop, the cable and Apple's servers. A TestFlight build has a known 90-day horizon; an App Store release has none.
- Capabilities matter for this app: the multicast networking entitlement (needed for sACN/Art-Net broadcast on a real device) is a restricted entitlement that a free personal team cannot hold [OCT: [Apple multicast article](https://developer.apple.com/news/?id=0oi77447)]. OSC over unicast UDP/TCP and CoreMIDI do not need it [BK].
- MXN cost of the program: US$99 is roughly MXN 1,800–2,000 at an assumed 18–20 MXN/USD. The exchange rate and Apple's actual peso charge were not verified.

### Gaps
- Apple's actual charge in Mexican pesos for the Developer Program, and whether IVA is added on top, was not found.
- No Apple primary page for TestFlight limits was fetched; all TestFlight figures are second-hand.
- Whether TestFlight-installed builds require Developer Mode on the iPad was not checked ([BK]: they do not; Developer Mode is for development-signed and sideloaded builds).
- No source covered "Apple Configurator alternatives on Windows" as such; pymobiledevice3 (`apps install`) and Sideloadly are the working equivalents found (see Q4).
- Ad-hoc distribution was not researched separately. [BK]: it needs the paid program and registered device UDIDs, and CI can export an ad-hoc IPA that installs over USB from Windows.

---

## Q3. Swift Playground on the iPad as a build tool (current version, limits, realistic role)

### Takeaway
Swift Playground can compile and run a real Metal app on the iPad itself and upload it to App Store Connect, and at least two developers have used it as their main tool. It is not a safe primary loop for this project: it has no debugger, Apple has left it on "life support" (one SDK bump in 2026, seven months late), and an app launched from inside it does not get the external display. Its realistic role is a secondary, on-device compile-and-try loop.

### Cited Findings
- Apple now calls the app "Swift Playground". The App Store version history shows 4.7 (17 March 2026) as the newest release, moving to Swift 6 and the iOS 26 SDK; Apple's own release-notes page still stops at 4.6 (31 Jan 2025). The sources conflict on "latest version" only because Apple's notes page is stale — [App Store: Swift Playground](https://apps.apple.com/us/app/swift-playground/id908519492); [Apple: Swift Playground release notes](https://developer.apple.com/swift-playground/release-notes/)
- A reviewer of 4.7 found no functional changes, only a Liquid Glass refresh and some regressions (toolbar customisation removed), noted the SDK came seven months after iOS 26, and described the app as on "life support". Breakpoints, widgets and Watch apps are still missing — [slatepad.org (17 Mar 2026)](https://slatepad.org/2026/03/17/swift-playground-ipad-ios-26-sdk-liquid-glass/)
- Since 4.0 (Dec 2021, iPadOS 15.2+) the iPad app can build iPhone/iPad apps, add Swift packages and upload to App Store Connect — [Apple: Swift Playground release notes](https://developer.apple.com/swift-playground/release-notes/)
- Upload prerequisites in Apple's guide: Apple Developer Program account, a custom icon from an imported image, team, bundle ID, version, category and minimum iPadOS. Capabilities are added from a menu; the examples named are Bluetooth, Calendar, Camera and Speech Recognition — [Apple Support: Swift Playground on iPad](https://support.apple.com/guide/playgrounds-ipad/share-a-playground-itc65b2d9a15/ipados)
- Apple's developer page lists SpriteKit, Bluetooth and Metal among usable frameworks — [Apple: Swift Playground](https://developer.apple.com/swift-playground/)
- A developer built a full-screen Metal 3D renderer (shadow mapping, bloom, audio synthesis, touch input) entirely on an iPad in Swift Playgrounds and distributed it through TestFlight. Problems reported: no real debugger, print debugging sometimes fails at startup, iCloud sync conflicts lost work, `Package.swift` cannot be edited in the app (Working Copy was used), and forcing landscape needed a custom plist referenced from `Package.swift`. Verdict: "very hard" (Jan 2023) — [Andy Stanton](https://andy.stanton.is/writing/about/concluding-a-metal-renderer-in-swift-playgrounds/)
- A developer who uses it as a full Xcode replacement (Oct 2024) reports: UIKit and SwiftUI both work; custom Info.plist keys work by adding `additionalInfoPlistContentFilePath` to the `.iOSApplication` product by hand; git works through Working Copy ("Link external repository"); upload to App Store Connect works from the iPad. Limits: no breakpoints and increasingly unreliable crash traces; no extra targets, so no unit/UI tests and no extensions; no simulators; **multi-window apps cannot be tested by running in Playgrounds and need a TestFlight build**; new SDKs arrive one to two months (or more) late — [mutatingfunc blog](https://mutatingfunc.github.io/blog/2024-10-12-app-development-on-ipad/)
- External display specifically: the author of an iPad external-display browser app tried a Playgrounds build and dropped it, because apps running inside Playgrounds never see the external screen ("iOS reports 1 screen") — [iPadA16_Screen_Extend](https://github.com/UtsavMandal2022/iPadA16_Screen_Extend)
- Capabilities are cases of a `Capability` enum in the manifest (for example `localNetwork(purposeString:bonjourServiceTypes:)`); a Japanese write-up concludes that anything not in that enum cannot be added. No source describes supplying a custom `.entitlements` file — [Qiita](https://qiita.com/hcrane/items/7740c0718b6516b2393c)
- The custom-plist property has a history of being dropped when the app rewrites the manifest (2021 feedback FB9824864) — [feedback-assistant reports #269](https://github.com/feedback-assistant/reports/issues/269)
- The `.swiftpm` app format has no app extensions, no UI-test targets and no run-script phases — [skyaaron.com](https://skyaaron.com/posts/swiftpm-app-projects/)
- An Apple Developer Forums thread reports an error when a `.metal` shader file was added to a Swift Playgrounds project; the resolution was not visible — [Apple Developer Forums: Swift Playground tag](https://developer.apple.com/forums/tags/swift-playground?page=2)
- No WWDC 2026 recap mentions Xcode for iPad or a new Swift Playground version — [MacRumors recap](https://www.macrumors.com/2026/06/08/wwdc-2026-recap/); [Michael Tsai](https://mjtsai.com/blog/2026/06/09/xcode-27-announced/)

### Inferences
- Viable secondary loop: Claude Code edits Swift on Windows and pushes to git; Working Copy on the iPad pulls into the linked `.swiftpm`; Swift Playground compiles and runs it on the M1 in seconds to minutes. This gives fast on-device feedback for the Metal renderer, AVFoundation decode, CoreMIDI and the editing UI.
- What that loop cannot cover: the projector output (the external scene is not delivered to apps run inside Playgrounds), the multicast entitlement, and any debugging beyond `print`. Those need a TestFlight or sideloaded build.
- The AI agent cannot see Playground compile errors. A human has to copy them back (or photograph the screen), which makes this loop slower than it looks for agent-driven work.
- Shipping risk: Swift Playground 4.7 carries the iOS 26 SDK while the platform is on iPadOS 27. A third-party blog says the iOS 27 SDK becomes mandatory for uploads from April 2027 ([fluttergo.ai](https://fluttergo.ai/blog/flutter-uiscene-xcode-27/)). If Apple does not update the app again, uploads from the iPad stop being accepted then, and the iOS 27 scene-accessory API for external displays [OCT] would not be available in its SDK. Do not make it the release pipeline.
- Because Metal shader files are doubtful in Playgrounds, runtime-compiled shader source (or a prebuilt `.metallib` resource) is the safer design, consistent with Q1.

### Gaps
- No full, current list of the `Capability` enum cases (whether CoreMIDI needs none, whether multicast is present) was found.
- Not verified on Swift Playground 4.7 / iPadOS 27: resource bundling of large video files, project size limits, build performance for a large Metal codebase, and whether `additionalInfoPlistContentFilePath` survives uploads today.
- The external-display failure inside Playgrounds comes from one repository on an A16 iPad (a mirroring-class device); it is consistent with the multi-window statement above but was not confirmed on an M1 iPad.
- "Swifty Compiler" and "Runestone" as alternatives were not researched. [BK]: Runestone is a text editor, not a compiler; no third-party on-device iOS app compiler that can sign and install apps is known.

---

## Q4. Debugging without a Mac; cloud Macs; VMs and Hackintosh; the "just buy a used Mac mini" baseline

### Takeaway
Logs, crash reports, IPA install and screenshots can all be pulled from the iPad on Windows with `pymobiledevice3`, so a log-driven debug loop is feasible. What is lost without a Mac is the interactive debugger, Instruments and the Metal frame debugger, which are exactly the tools a GPU-heavy app benefits from. Hackintosh/VM is a dead end from Xcode 27 onward (Apple silicon only). A used Mac mini M1 in Mexico is listed at roughly MXN 6,000–10,000, which is the honest baseline every other route should be judged against.

### Cited Findings

**Device tooling on Windows**
- `pymobiledevice3` is a pure-Python tool supported on Windows (iTunes drivers required). Commands that need no tunnel: `syslog live` (with process filter), `crash ls` / `crash pull`, `apps install ./MyApp.ipa`, `amfi enable-developer-mode`. Developer services on iOS 17+ need a tunnel; the current README describes it as rootless and automatic, including on Windows, and `developer dvt screenshot` is the screenshot path on iOS 17+ — [doronz88/pymobiledevice3](https://github.com/doronz88/pymobiledevice3); [pymobiledevice3 docs](https://doronz88.github.io/pymobiledevice3/)
- LLDB debugging on a physical iPhone from Linux was verified by the omarchy/xtool kit on 2026-09-09 (iOS 26.5 SDK), and not re-run on the Swift 6.4 / Xcode 27 set — [omarchy-apple-dev](https://github.com/joshuaswarren/omarchy-apple-dev)
- Swift Playground offers no breakpoints (see Q3) — [mutatingfunc blog](https://mutatingfunc.github.io/blog/2024-10-12-app-development-on-ipad/)
- Things a 2026 "iOS on Windows" survey lists as needing a Mac: the iOS Simulator, native crash debugging with Xcode's debugger, and Xcode's visual tools — [gist: State of iOS Development on Windows in 2026 (Feb 2026)](https://gist.github.com/swapp1990/13d115f7f2bd300c4f900d73be754bb2)
- Web content debugging from Windows: Apple's Web Inspector is macOS-only. `ios-webkit-debug-proxy` bridges the inspector protocol over USB but a November 2026 comparison rates it unreliable; the commercial "Inspect" app claims Windows support for iOS Safari and WebViews (vendor claim). App WebViews are inspectable only if the build sets `isInspectable = true` (iOS 16.4+) — [webdebugx.com](https://webdebugx.com/blog/webview-remote-debugging-explained/); [inspect.dev](https://inspect.dev/guides/debug-mobile-webviews); [Apple Developer Forums 727049](https://developer.apple.com/forums/thread/727049)

**Cloud Macs**
- Scaleway Mac mini M1: €0.11/hour or €75/month with a 24-hour minimum lease (smallest bill €2.64); M4-S tier €0.22/hour. Third-party comparison figures — [nomac.app comparison 2026](https://nomac.app/blog/cloud-mac-services-compared-2026); [nomac.app: rent a Mac by the hour](https://nomac.app/blog/rent-a-mac-by-the-hour)
- AWS EC2 Mac: about US$0.65/hour for M1 in US East with a mandatory 24-hour Dedicated Host allocation, so about US$15.60 minimum per rental; M2 about US$0.88/hour; M4 about US$1.23/hour. Third-party figures — [nomac.app: rent a Mac by the hour](https://nomac.app/blog/rent-a-mac-by-the-hour)
- MacinCloud pay-as-you-go: from US$1/hour or US$4/day, prepaid in blocks (the page mentions both 25 and 30 hours), no refunds, credit lapses after 60 days without login, and the account is a non-admin user on a shared Mac — [MacinCloud PAYG](https://www.macincloud.com/pages/payg.html)
- MacStadium about US$199/month; XcodeClub about US$34/month (Feb 2026 gist) — [gist](https://gist.github.com/swapp1990/13d115f7f2bd300c4f900d73be754bb2)
- MacRun rents a dedicated Mac mini for US$15/day or US$59/week (vendor page) — [macrun.dev](https://macrun.dev/guides/unity-ios-build-without-mac)

**Hackintosh / VM**
- Apple's release notes say Xcode 27 "will only install and run on Apple silicon Macs" (quoted by a developer blog); host floor at release was macOS Tahoe 26.6 — [blakecrosley.com](https://blakecrosley.com/blog/xcode-27-drops-intel)
- macOS 27 does not run on Intel; Hackintosh builds top out at macOS 26 Tahoe; Tahoe security patches on Intel are expected until about 2028 — [hackintoshbuilder.com](https://www.hackintoshbuilder.com/is-hackintosh-dead/); [Yahoo Tech](https://tech.yahoo.com/ai/apple-intelligence/articles/macos-27-means-end-hackintosh-185246201.html)
- The Feb 2026 survey rates Hackintosh "Very High" hassle, unreliable and against Apple's terms — [gist](https://gist.github.com/swapp1990/13d115f7f2bd300c4f900d73be754bb2)

**Buying a Mac (Mexico)**
- MercadoLibre México asking prices for used Mac mini M1: 8 GB/256 GB mostly MXN 6,000–9,790; 16 GB/256 GB MXN 7,000–11,000; 16 GB/512 GB about MXN 10,000. One used Mac mini M2 bundle at MXN 14,500. These are undated listing prices, not sold prices — [MercadoLibre: Mac mini M1](https://listado.mercadolibre.com.mx/mac-mini-m1); [MercadoLibre: Mac mini usada](https://listado.mercadolibre.com.mx/mac-mini-usada)
- The Mac mini (M1, 2020) is on Apple's macOS 27 compatibility list — [Apple Support 127255](https://support.apple.com/en-us/127255)

### Inferences
- A workable Mac-free debug stack: (1) an on-screen HUD in the app (fps, frame time, dropped frames, decoder state, thermal state, memory); (2) structured logging with `os_log`/`Logger` read live on the laptop through `pymobiledevice3 syslog live`, which the AI agent can run and read itself; (3) `crash pull` for crash logs, symbolicated on CI [BK]; (4) TestFlight crash reports as a backstop; (5) optional remote log sink over the LAN to the laptop.
- The i7-6700HQ/GTX 960M laptop cannot run any current Xcode by any route. A Tahoe VM or Hackintosh would be stuck on Xcode 26.x, which will stop being accepted for App Store uploads when the iOS 27 SDK becomes mandatory (third-party date: April 2027). Not worth the effort.
- A cloud Mac cannot see the iPad on the desk over USB, so it gives the Simulator, Xcode's UI and Instruments on simulated hardware only. It does not give GPU profiling of the real iPad or the real projector output. Its main use is occasional chores (first Xcode Cloud workflow, App Store screenshots, a tricky signing problem). Scaleway at about €2.64 a day is the cheapest sourced option.
- The used Mac mini M1 baseline: about MXN 7,000–9,000 is in the same range as 4–5 years of the developer programme fee, runs macOS 27 and Xcode 27, and restores the debugger, Instruments, Metal frame capture, device console and wireless device debugging. Claude Code also runs on macOS [BK]. For a "robust and professional" GPU app, this is the highest-value purchase available; the Mac-free routes below are the fallback if it is truly off the table.

### Gaps
- `pymobiledevice3` behaviour on iPadOS 27 specifically was not confirmed (docs speak of "iOS 17+").
- No working iOS Simulator on Windows exists according to every source seen; nothing contradicted this, but no primary statement was fetched.
- Scaleway and AWS prices are from comparison blogs, not provider pages.
- The asterisk on the M1 mini's "Mostly Compatible" macOS 27 rating at EveryMac was not explained.
- Sold (not asking) prices for used Macs in Mexico were not found.

---

## Q5. Cross-platform routes that move development and testing onto Windows

### Takeaway
Every route still needs a macOS machine somewhere to produce the iOS binary; the routes differ in how much can be developed and tested on Windows before that step, and in whether they can meet the hard requirements (independent projector output, hardware-decoded multi-layer video at 60 fps, MIDI). A pure web app/PWA fails on the projector output and MIDI. Web content inside a native shell, React Native + WebGPU, and Unity are the three that give a real Windows-side loop; each has an unproven piece exactly where this app is most demanding.

### Cited Findings

**(a) Web app / PWA in Safari, and web-in-a-native-shell**
- iOS/iPadOS support table (updated 13 Oct 2026): WebGL 2 since 15.0; WebGPU since 26.0; WebCodecs since 16.4; Screen Wake Lock since 16.4 (18.4 for installed web apps); Fullscreen API iPad-only; OPFS since 15.2 with writable streams since 26.0; persistent storage since 15.2; WebTransport since 26.4. Not supported: Presentation API, Web Bluetooth, WebSerial/WebHID/WebNFC, getDisplayMedia, Background Sync/Fetch, and the public File System Access API. Web MIDI and Window Management are not listed at all — [firt.dev iOS PWA compatibility](https://firt.dev/notes/pwa-ios/)
- Safari 26.0 enabled WebGPU by default on iPadOS; on iPadOS 26 sites added to the Home Screen open as web apps by default — [WebKit: Features in Safari 26.0](https://webkit.org/blog/17333/webkit-features-in-safari-26-0/)
- Web MIDI is unsupported in every Safari release through 27.x including iOS; other iOS browsers share WebKit so they do not help — [caniuse: Web MIDI](https://caniuse.com/midi)
- A 2026 investigation of second-screen output from iOS Safari concluded that without the Presentation API the browser yields mirroring only over AirPlay — [Pixel-Paladin issue #46](https://github.com/phibu/Pixel-Paladin/issues/46)
- Stage Manager with an external display is available on the iPad Air (5th generation); windows can be moved to the external display — [Apple Support: Stage Manager](https://support.apple.com/en-nz/105075)
- Safari's "Hide Toolbar" setting does not persist after Safari closes, and iPadOS has no universal fullscreen control — [Yahoo Tech](https://tech.yahoo.com/apps/articles/full-screen-ipad-safari-video-150000128.html)
- Storage: an origin may use up to 60% of total disk in a browser app and up to 15% in other apps that embed WebKit; overall quotas are 80% and 20%; Home Screen web apps get the browser quota; data is best-effort unless `navigator.storage.persist()` is granted (Safari 17+/iPadOS 17+) — [WebKit: Updates to Storage Policy (2023)](https://webkit.org/blog/14403/updates-to-storage-policy/)
- WebCodecs on mobile WebKit: a 2026 Interop proposal reports crashes caused by aggressive hardware-decoder limits and VideoFrame leaks into WebGL/OffscreenCanvas on mobile WebKit, while rating desktop Safari acceptable. This is a developer's proposal, not a WebKit statement — [web-platform-tests/interop issue #1378](https://github.com/web-platform-tests/interop/issues/1378)
- Multiple `<video>` elements: one blog documents reproducible iOS 17–18 crashes with several WebM elements and recommends HEVC-with-alpha in MP4/MOV, which iOS decodes in hardware — [bobbykegel.dev](https://bobbykegel.dev/blog/transparent-video-safari-ios)
- Video-to-texture upload slowed significantly with Safari 15's GPU-process media (older WebKit bug) — [WebKit bug 231031](https://bugs.webkit.org/show_bug.cgi?id=231031)
- Native shell evidence: an open-source iPad app puts a `WKWebView` on an HDMI monitor through the `UIWindowSceneSessionRoleExternalDisplayNonInteractive` scene at the monitor's native resolution (it picks the largest `availableModes` entry), with the iPad as controller. WebKit's native video fullscreen crashes in that non-interactive window, so the app emulates fullscreen with CSS. iPadOS returns the monitor to mirroring when the app leaves the foreground — [iPadA16_Screen_Extend](https://github.com/UtsavMandal2022/iPadA16_Screen_Extend)
- Capacitor 8.5's UIScene template starts a second, independent web-app instance (own WKWebView, bridge and plugins) when an external display connects, and leaks web views on disconnect; filed as a bug — [Capacitor issue #8648](https://github.com/ionic-team/capacitor/issues/8648)

**(b) Flutter**
- External-display plugins exist but are weak on iOS: one fork runs a second FlutterEngine for the external screen and needs the UIScene lifecycle; another fork rewrote the iOS side for scenes and states it was never tested on real hardware (simulator build only) — [hig-dev/presentation-displays](https://github.com/hig-dev/presentation-displays); [AppsDevTeam/presentation-displays](https://github.com/AppsDevTeam/presentation-displays)
- Flutter made UIScene the default in 3.41 (Feb 2026); its default template sets `UIApplicationSupportsMultipleScenes` to false — [Flutter docs: UIScene adoption](https://docs.flutter.dev/release/breaking-changes/uiscenedelegate)
- [OCT] Flutter GPU cannot sample external platform textures (MTLTexture/IOSurface) without a copy; an import API is only a proposal — [flutter#194142](https://github.com/flutter/flutter/issues/194142)
- Flutter iOS builds on Linux via xtool are release-only, arm64-only, with no hot reload — [omarchy-apple-dev](https://github.com/joshuaswarren/omarchy-apple-dev)

**(c) React Native / Expo + Skia / WebGPU**
- EAS builds, signs and submits iOS apps from Windows; hot reload runs on a physical device over Wi-Fi; the Feb 2026 survey rates this route as covering about 95% of needs for ordinary apps — [gist](https://gist.github.com/swapp1990/13d115f7f2bd300c4f900d73be754bb2)
- React Native Skia v3 renders through Graphite and hands camera/video buffers to React Native WebGPU (Dawn) — [React Native Skia: migrating to v3](https://wcandillon.github.io/react-native-skia/docs/getting-started/migration/)
- React Native WebGPU announced external-texture import for video and camera feeds on 1 June 2026 — [William Candillon on X](https://x.com/wcandillon/status/2061357737598943560)
- A third-party video library on that stack (beta since 19 Oct 2026, tested on two devices) reports 4K60 preview at 355–358 of 360 frames on an iPhone 15 Pro, with NV12 frames converted YUV→RGB on the GPU; its README says to check status before production use, and long sessions, HDR, audio and A/V sync are unqualified — [react-native-skia-webgpu-video](https://github.com/batical/react-native-skia-webgpu-video); [PR #28](https://github.com/batical/react-native-skia-webgpu-video/pull/28)

**(d) Unity, Godot**
- Unity: the project can be generated on Windows but compiling needs Xcode; Unity suggests Build Automation for developers without a Mac — [macrun.dev Unity guide](https://macrun.dev/guides/unity-ios-build-without-mac)
- Unity's manual lists iOS among multi-display platforms (`Display.displays`, `Display.Activate()`). A 2024 thread reports `Camera.targetDisplay` does work on iOS but warns that assigning a UIScreen to a UIWindow no longer works under UIScene when targeting iOS 16, requiring edits to Unity's generated code. Older threads report crashes and persistent mirroring — [Unity manual: Multi-display](https://docs.unity3d.com/2023.2/Documentation/Manual/MultiDisplay.html); [Unity Discussions 1553142](https://discussions.unity.com/t/ios-and-multidisplay-does-it-work-at-all/1553142); [Unity forum: URP multiple displays](https://forum.unity.com/threads/urp-multiple-displays.816915/)
- Unity VideoPlayer uses the OS codecs; the 6.3 manual lists HEVC hardware decoding on iOS from the A9 chip — [Unity 6.3 manual: video encoding compatibility](https://docs.unity3d.com/6000.3/Documentation/Manual/video-encoding-compatibility.html)
- Unity Personal is free up to US$200,000 of combined revenue and funding; Pro is US$2,310/seat/year since 12 Jan 2026 — [Unity pricing updates](https://unity.com/products/pricing-updates)
- Godot: official docs require a Mac with Xcode for iOS export; an October 2026 test of Godot 4.7.2 generated the Xcode project on Windows/Linux, leaving compile/sign/upload to macOS; C# projects hard-require a macOS host; an open-source helper builds an unsigned IPA on GitHub — [Godot docs: exporting for iOS](https://github.com/godotengine/godot-docs/blob/master/tutorials/export/exporting_for_ios.rst); [macrun.dev Godot guide](https://macrun.dev/guides/godot-ios-export-without-mac); [mak448a/build-ios](https://github.com/mak448a/build-ios)
- [OCT] Godot core video is Ogg Theora on the CPU with no hardware decode — [Godot docs: playing videos](https://docs.godotengine.org/en/stable/tutorials/animation/playing_videos.html)

**(e) Rust + wgpu / Bevy; C++ frameworks**
- Every Bevy/wgpu iOS workflow found ends in Xcode: cargo builds a static library for `aarch64-apple-ios`, which is linked and signed in an Xcode project on macOS — [jinleili/bevy-in-app](https://github.com/jinleili/bevy-in-app); [Latent Cat: wgpu cross-platform](https://latentcat.com/en/blog/wgpu-cross); [Bevy iOS walkthrough](https://thierryberger.com/drafts/bevy-ios-ads/)
- [OCT] wgpu ships a breaking major release about every three months (v30.0.1 on 2026-08-22) — [wgpu releases](https://github.com/gfx-rs/wgpu/releases)
- openFrameworks iOS external display: the evidence found is from 2010–2012 forum threads (a contributed branch with an `iosExternalDisplayExample`; only one screen could host the GL view) — [openFrameworks forum](https://forum.openframeworks.cc/t/external-display-support-for-ios/9416)
- [OCT] A sokol_gfx-based framework could not play HAP on iOS until BC formats were enabled behind `supportsBCTextureCompression` (Oct 2026) — [TrussC issue #645](https://github.com/TrussC-org/TrussC/issues/645)

**(f) Kotlin/Compose Multiplatform, .NET MAUI**
- KMP from Windows: only the Kotlin compile happens on Windows; framework linking, the Swift build and signing happen on macOS runners — [dev.to/nesimrazon](https://dev.to/nesimrazon/shipping-an-iphone-app-without-a-mac-kotlin-multiplatform-a-cloud-mac-and-testflight-2jgc)
- .NET MAUI: Hot Restart (deploy to an iOS device from Windows without a Mac) exists only in Visual Studio 2022 17.14, Debug configuration only, and needs the paid Apple programme; Visual Studio 2026 requires Pair to Mac — [Microsoft Learn: Hot Restart](https://learn.microsoft.com/en-us/dotnet/maui/ios/hot-restart?view=net-maui-10.0); [Microsoft Learn: Pair to Mac](https://learn.microsoft.com/en-us/dotnet/maui/ios/pair-to-mac)

### Inferences

Route comparison. "Win %" is my estimate of the share of development and testing that can happen on the Windows laptop; it is a judgement, not a sourced number.

| Route | 60 fps multi-layer HW video + mesh warp on M1 | Independent projector output | MIDI / OSC | iOS build from Windows | Win % | Verdict |
|---|---|---|---|---|---|---|
| Native Swift + Metal + AVFoundation | Best-supported path: AVFoundation → Metal zero-copy [BK] | Native scene API; first-class | CoreMIDI, Network.framework native | CI runner; optional xtool in WSL2 | ~15–25% (pure logic, shader math) | Best product fit, worst Windows loop |
| Pure web app / PWA | WebGL2/WebGPU fine; multi-video decode on mobile WebKit is the weak point | **Blocker**: no Presentation or Window Management API; only a Safari window dragged over with Stage Manager | **Blocker for MIDI**: no Web MIDI. OSC only via WebSocket/WebTransport bridge | No build needed | ~90% | Good prototype vehicle, not shippable as the product |
| Web core in WKWebView shell (Capacitor or custom) | Same WebKit limits; two web views = two separate GPU contexts | Works (WKWebView on external scene shown at native resolution) | Through native plugins | Shell built on CI; web layer hot-served from laptop | ~75–85% | Fastest Windows loop that can still reach the projector; robustness risk in video |
| React Native + WebGPU/Skia (Expo/EAS) | Promising (4K60 preview reported) but beta | No module found; needs a custom native Swift module | Native modules | EAS cloud; JS hot reload on device from Windows | ~60–70% | Viable but stacked on beta libraries |
| Unity | Engine handles meshes trivially; video via OS decoders; multi-video cost unproven on iOS | Documented, but reports of breakage under UIScene | Plugins / C# sockets | Unity Build Automation or CI | ~80–90% (Editor on Windows) | Strong Windows loop; external-display reliability and app feel are the risks |
| Flutter | Needs a native Metal renderer anyway (no zero-copy texture import) | Plugins untested on hardware | Plugins | CI | ~50% (UI only) | No advantage over native for this app |
| Rust + wgpu (+ Swift shell) | Renderer portable; video decode interop is custom per platform | Must be written in the Swift shell | Rust crates / native | CI + Xcode project | ~60% (renderer on Windows DX12/Vulkan) | Technically sound, heavy for a solo developer |
| Godot | **Blocker** without a custom video extension (Theora/CPU only) | Unknown | Extensions | Xcode on CI | high | Not suitable |
| KMP/Compose, .NET MAUI | UI layers only; renderer still native | Native code needed | Native | macOS needed (MAUI: paired Mac) | low | No benefit here |
| openFrameworks / Cinder / SDL3 / bgfx / sokol | Possible; iOS support is thin and old | Evidence is 2012-era or absent | Add-ons | Xcode on CI | ~50% | High maintenance, little current iOS evidence |

- The decisive architectural point for web-based routes: the projector view and the iPad editing view would be two WKWebViews, hence two JavaScript worlds and two GPU contexts. Textures and decoded video frames cannot be shared between them, so either the output view decodes and renders everything itself and the editor shows a simplified preview, or video is decoded twice. A native Metal app shares one device and one set of textures across both screens [BK].
- The web stack remains valuable as a **throwaway prototype** tool: warp math, mesh editing UX, mask tools and the layer model can be designed and tested in Chrome on Windows and on the iPad's Safari with no build at all, then ported.
- Unity's Windows loop is real, but a mapping tool is mostly a precise 2D editing UI plus a compositor; Unity adds app size, battery/thermal overhead and a licence threshold while its iOS second-display path has open complaints. It is the pragmatic choice only if the developer already knows Unity.
- For agent-driven development, the routes rank by "can the agent run and observe the result itself": web (yes, in a browser on Windows) > Unity (partially, via editor scripts) > RN (JS logic yes, native no) > native Swift (only with xtool in WSL2 plus device logs).

### Gaps
- No source directly tested a Safari window moved to an external display via Stage Manager for true chrome-free fullscreen on iPadOS 26/27; the conclusion that it is not chrome-free or robust is inferred from the absence of the APIs and the Hide Toolbar behaviour.
- No benchmark found for concurrent `VideoDecoder` instances or multiple hardware-decoded `<video>` layers on an M1 iPad.
- Whether WebGPU in Chrome runs acceptably on the GTX 960M under Windows 10 was not checked.
- SDL3, Cinder, bgfx and sokol on iOS (external display, video) returned no usable 2025–2026 evidence. Unreal was not researched this session ([OCT]: 5% royalty above US$1M; heavy on mobile).
- Unity's official terms on using Personal for a non-game app under US$200k were not found (a secondary blog labels Personal "games and entertainment apps only").
- Compose Multiplatform's external-display and GPU story on iOS was not researched.
- React Native WebGPU's own production-readiness statement and any external-display module were not found.

---

## Q6. What stack do existing iPad VJ/mapping apps use?

### Takeaway
Almost nothing is published. The only hard facts found are who makes the apps and their size/features; the frameworks are not disclosed. The circumstantial evidence (small binaries, solo iOS developers, long App Store histories) points to native code, but that is inference.

### Cited Findings
- Lazy Lighting: made by Audity Apps LLC, a solo founder/developer (Jake Silverstein) in Tokyo; rebuilt around projection mapping in November 2025; runs on iPhone/iPad (iOS 17+), Android 8+, and Android TV/Google TV projectors through a companion "Link" app; output over HDMI or AirPlay; free download with monthly, annual and lifetime Pro; the press kit claims 3.5 million+ mappings created and a 4.6 rating from 1,000+ ratings. No technology is named — [Lazy Lighting press kit](https://lazylighting.com/press)
- Lazy Lighting's App Store download is 98.3 MB and the subscription is roughly US$2–10 a month — [App Store: Lazy Lighting](https://apps.apple.com/us/app/lazy-lighting/id6751762579)
- TouchViZ: published by Hexler LLC; 12 MB; two-channel video mixer with 10 blend modes, 54 effects, camera input and external display output; no mesh warping — [App Store: TouchViZ](https://apps.apple.com/us/app/touchviz/id486139371); [videomapping.store roundup](https://videomapping.store/projection-mapping-app/)
- VS – Visual Synthesizer: by Imaginando Lda; VS 2 has eight layers of shaders, images or video, custom shader coding, and an AUv3 plugin version — [App Store: VS 2](https://apps.apple.com/us/app/vs-visual-synthesizer-2/id6749264228)
- Takete: praised by a forum user for its grid of audio/video loops and HDMI output; no developer or technology information found — [Loopy Pro forum](https://forum.loopypro.com/discussion/comment/971033/)
- ProMapper appears in one roundup as a standalone iPhone/iPad mapper — [videomapping.store roundup](https://videomapping.store/projection-mapping-app/)

### Inferences
- Lazy Lighting ships on iOS, Android and Android TV from one solo developer, which suggests a cross-platform framework or a shared core rather than three native codebases. The 98 MB size is consistent with that but proves nothing.
- TouchViZ at 12 MB is almost certainly native (a game engine or web runtime would not fit). [BK]: Hexler's other apps are native C++/OpenGL-style code.
- VS shipping as an AUv3 plugin implies a native audio-plugin-capable codebase; AUv3 extensions cannot be built in Swift Playground or easily from a web or Unity stack.
- The market signal: the "easy" end (Lazy Lighting) is winning on distribution and simplicity, not on engine technology. The stack choice should serve reliability and iteration speed.

### Gaps
- No public statement of the framework or graphics API for Lazy Lighting, Pro Mapper, TouchViZ, VS, GoVJ or Takete. GoVJ's developer was not found. Procreate Dreams was not researched ([BK]: Procreate uses its own Metal engine).

---

## Q7. Reusable open-source building blocks and their licences

### Takeaway
The mapping applications themselves (MapMap, LPMT, Splash) are GPL and cannot be linked into an App Store app; use them as references only. The useful pieces are permissively licensed: ofxPiMapper (MIT) for warp logic, ISF (MIT shader files, BSD/Apache toolchain), HAP (BSD), and MIT Swift packages for OSC, MIDI, Art-Net and sACN. Most need porting, because the Metal-based ISF and HAP code targets macOS.

### Cited Findings

**Mapping/warp code**
- ofxPiMapper (openFrameworks add-on): MIT, copyright Krisjanis Rijnieks and contributors 2014–2021 — [ofxPiMapper LICENSE](https://github.com/kr15h/ofxPiMapper/blob/master/LICENSE.md)
- A fork lists grid/mesh warping as a "to do", suggesting upstream ofxPiMapper is quad/triangle based — [magdesign/ofxPiMapper](https://github.com/magdesign/ofxPiMapper)
- MapMap: GPL v3; supports quads, triangles and meshes — [mapmapteam/mapmap](https://github.com/mapmapteam/mapmap)
- LPMT (Little Projection Mapping Tool): GPL-3.0, C++/openFrameworks, quad warping — [hvfrancesco/lpmt](https://github.com/hvfrancesco/lpmt)
- [OCT] Splash: GPLv3, Linux/macOS, calibration and blending — [Splash docs](https://sat-mtl.gitlab.io/documentation/splash/en/)

**Shaders (ISF)**
- ISFMSLKit (Vidvox's ISF-on-Metal, used by VDMX6) is BSD-licensed with MIT/BSD/Apache dependencies; it transpiles GLSL → SPIR-V (glslang) → MSL (SPIRV-Cross), caches compiled binaries, and bundles prebuilt libraries. Vidvox's list tags it macOS-only — [mrRay/ISFMSLKit](https://github.com/mrRay/ISFMSLKit); [Vidvox: ISF for Metal](https://vdmx.vidvox.net/blog/isf-for-metal)
- SPIRV-Cross is Apache-2.0 and lists iOS among tested platforms — [KhronosGroup/SPIRV-Cross](https://github.com/KhronosGroup/SPIRV-Cross)
- The Vidvox ISF-Files shader collection is MIT — [Vidvox/ISF-Files](https://github.com/Vidvox/ISF-Files)

**Video (HAP)**
- The HAP codec project is under FreeBSD (BSD 2-clause) terms; AVPro lists HapInAVFoundation under macOS as BSD 2-Clause. The upstream hap-in-avfoundation LICENSE file also contains an LGPL 2.1-or-later notice for some component — [hap-in-avfoundation LICENSE](https://github.com/Vidvox/hap-in-avfoundation/blob/master/LICENSE); [RenderHeads licences](https://renderheads.com/content/docs/AVProVideo-v3/articles/licenses.html)
- HAP on iOS depends on BC texture support, checked at runtime with `MTLDevice.supportsBCTextureCompression` (iOS 16.4+); a framework's fix for this in October 2026 still listed real-device HAP playback as untested — [TrussC PR #674](https://github.com/TrussC-org/TrussC/pull/674)
- [OCT] Apple: "Some GPU devices in the Apple7 and Apple8 families support BC texture compression in iPadOS"; all GPUs from Apple9 onward do — [Metal Feature Set Tables](https://developer.apple.com/metal/Metal-Feature-Set-Tables.pdf)

**Control protocols (Swift)**
- OSCKit (orchetect): MIT, iOS supported, current 2.1.1 — [orchetect/OSCKit](https://github.com/orchetect/OSCKit)
- MIDIKit (orchetect), now showing as "swift-midi": MIT, MIDI 1.0 and 2.0, iOS/iPadOS 12+ — [orchetect/MIDIKit](https://github.com/orchetect/MIDIKit)
- ArtNet (MillerTechnologyPeru): pure-Swift Art-Net library tagged MIT — [MillerTechnologyPeru/ArtNet](https://github.com/MillerTechnologyPeru/ArtNet)
- sACNKit (dsmurfin): Swift implementation of ANSI E1.31-2018 tagged MIT — [dsmurfin/sACNKit](https://github.com/dsmurfin/sACNKit)
- [OCT] Art-Net is royalty-free but needs an OEM code and a credit line — [art-net.org.uk](https://art-net.org.uk/)

**Frame sharing / NDI**
- [OCT] Syphon is a macOS framework; its README does not mention iOS — [Syphon-Framework](https://github.com/Syphon/Syphon-Framework)
- [OCT] NDI SDK terms changed in April 2026 (6.2.1); an exclusion list appears to cover iOS/Android and to require a commercial agreement, so NDI on iPad needs written confirmation from NDI — [NDI SDK licensing](https://docs.ndi.video/all/developing-with-ndi/sdk/licensing)
- [OCT] Ableton Link on iOS is available through LinkKit under a royalty-free licence; the generic library is GPLv2+ — [Ableton/LinkKit](https://github.com/Ableton/LinkKit)

### Inferences
- GPL code cannot be shipped in an App Store binary without the copyright holders' permission (the store's terms conflict with GPL obligations) [BK]; read MapMap/LPMT/Splash for ideas, do not copy code.
- Corner-pin (4-point homography) and bilinear/bezier grid warps are small, well-known pieces of maths; an AI agent can write them from scratch faster than a port. The valuable thing to borrow from ofxPiMapper is interaction design (surface types, vertex snapping, per-surface sources).
- ISF on iPad is a porting job, not a drop-in: the portable C++ ISF parser/GLSL generator plus glslang + SPIRV-Cross can in principle be built for iOS, but no iOS build of ISFMSLKit was found. An alternative is to convert ISF shaders to MSL offline (on CI) and ship MSL, which also avoids App Review questions about downloaded code.
- HAP on this specific iPad is uncertain: the M1 Air is in the "some Apple7 devices" group, so BC support must be probed at runtime. H.264/HEVC through the hardware decoder should be the baseline codec, with HAP as an optional extra. The LGPL notice inside hap-in-avfoundation must be resolved before static linking on iOS.
- Structured-light calibration: OpenCV is Apache-2.0 since 4.5 and ships an iOS framework [BK]. It is a later-phase feature and adds tens of MB.

### Gaps
- Which component the LGPL notice in hap-in-avfoundation covers.
- Whether the M1 iPad Air reports `supportsBCTextureCompression == true` (must be tested on the device).
- Licence files of the ArtNet and sACNKit packages were not opened (GitHub tags only), nor their maintenance status.
- OpenCV iOS licence/size and any ready-made Swift structured-light code were not researched this session.
- JS-side libraries (OSC over WebSocket, etc.) were not researched because the pure-web route is blocked on other grounds.

---

## Q8. App Store requirements relevant to shipping later (review, IAP, account type, Mexico)

### Takeaway
An individual account is sufficient (no D-U-N-S), and nothing about a projection-mapping app is inherently hard to get through review. The rules that shape the design are: sell Pro through in-app purchase, do not download executable code or shaders that change functionality, and expect the app to be foreground-only. For Mexico, Apple asks tax-registered individuals for RFC, CURP and the tax ID certificate, and the developer has IVA/ISR obligations that need an accountant.

### Cited Findings
- Individuals and sole proprietors do not need a D-U-N-S number; identity is verified with an Apple Account with two-factor authentication, legal name and government photo ID; the individual's legal name appears as the seller. Third-party guides — [catdoes.com](https://catdoes.com/blog/apple-developer-account-setup); [superapp.dev](https://superapp.dev/blog/apple-developer-account-cost)
- Apple's "Provide tax information" help page: tax-registered individuals in Mexico supply RFC, CURP and the Cédula de Identificación Fiscal; in the listed categories the developer is responsible for paying IVA to the Mexican tax authority; in one RFC scenario Apple deducts IVA on its commission and an ISR withholding calculated on monthly sales, and issues a monthly commission invoice and withholding statement — [Apple: Provide tax information](https://developer.apple.com/help/app-store-connect/manage-tax-information/provide-tax-information/)
- Apple's Mexico-specific contract exhibits exist in Spanish (dated 29 Jan 2026) — [Exhibits to Schedule 2 and 3, Spanish (Mexico)](https://developer.apple.com/support/downloads/terms/exhibits/Exhibits-to-Schedule-2-and-3-Spanish-Mexico.pdf)
- Payout prerequisites: signed Paid Apps Agreement, bank account entered under Business > Agreements > Bank Accounts, and tax forms; Mexican residents see an extra tax form besides the US one — [goodbarber help (ES)](https://es.goodbarber.com/help/configurar-las-suscripciones-en-las-tiendas-apple-y-google-r128/configurar-la-informacion-de-acuerdos-impuestos-y-datos-bancarios-en-app-store-connect-a393/)
- General Mexican digital-platform regime in 2026 (not Apple-specific): ISR withholding rates of 2.1%, 4% and 1% by activity; IVA withholding of 50% with RFC or 100% without; without RFC, 20% ISR — [siemprealdia.co (Nov 2026)](https://siemprealdia.co/mexico/fiscal/regimen-fiscal-de-plataformas-digitales/)
- [OCT] Guideline 3.1.1: features must be unlocked with in-app purchase, not licence keys; a free trial for a non-subscription app can be a zero-price non-consumable. 2.5.2: no downloading or executing code that changes features. 4.7: HTML5/JS mini apps and plug-ins are allowed under the developer's responsibility. 2.5.4: background modes only for their intended purposes — [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [OCT] Small Business Program: 15% commission for developers under US$1M in prior-year proceeds — [Apple Small Business Program](https://developer.apple.com/app-store/small-business-program/)
- [OCT] From iOS 27 an app receives the external non-interactive scene only after registering a scene accessory, and apps built with the Xcode 27 SDK must use the UIScene lifecycle — [moonlight-ios PR #4](https://github.com/jamaikak/moonlight-ios/pull/4); [ExternalDisplayDemo (iOS 27)](https://github.com/tangzzz-fan/ExternalDisplayDemo)
- Before TestFlight or submission, Export Compliance and App Privacy answers are required — [dev.to/maclessdev](https://dev.to/maclessdev/how-to-build-and-ship-an-ios-app-without-a-mac-17o5)

### Inferences
- User-imported ISF/GLSL shaders are the one review-sensitive feature: they are interpreted content that does not change the app's purpose, which is the same position VS 2 ("custom shader coding") already ships with. Keep shaders user-supplied or bundled, never silently downloaded.
- Lazy Lighting's model (free download, monthly/annual/lifetime Pro via IAP) is evidently acceptable to App Review and is the obvious template.
- App Store screenshots at exact device sizes are awkward without a simulator (noted in Q3); screenshots can be taken on the real iPad, and only iPad sizes are needed for an iPad-only app [BK].
- Mexican tax specifics (which regime, whether Apple's withholding is final, CLABE vs foreign account) need a contador; the sources establish only that RFC + CURP + CIF are requested and that IVA/ISR apply.

### Gaps
- Apple's exact ISR withholding rate for Mexican individuals and whether a Mexican bank account is required were not found.
- App Review guidelines were not re-fetched this session; quoted rules are inherited from the October note.
- Whether the multicast entitlement request is still handled by form and how long approval takes in 2026 is unknown ([OCT]: only 2020–21 anecdotes).

---

## Q9. Decision: ranked routes and stacks, and what the first prototype must prove

### Takeaway
Best fit for the product is native Swift + Metal + AVFoundation, structured as a Swift package, built and signed on a cloud macOS runner, installed through TestFlight (with the paid programme), with device logs read on Windows. The honest caveat is that a used Mac mini M1 (about MXN 6,000–10,000 asking) removes most of the friction this plan works around, so "no Mac" should be treated as a budget decision to revisit, not a fixed constraint. If fast iteration on Windows matters more than peak robustness, the fallback is a web-technology core in a thin native shell.

### Cited Findings
(All evidence for this section is cited in Q1–Q8; the key items are repeated here for the report writer.)
- Native pipeline works with no Mac and costs US$0 on public repos or about 190 free macOS minutes on private ones; one measured TestFlight run took about six minutes — [GitHub Docs pricing](https://docs.github.com/en/billing/reference/actions-runner-pricing); [dev.to/nesimrazon](https://dev.to/nesimrazon/shipping-an-iphone-app-without-a-mac-kotlin-multiplatform-a-cloud-mac-and-testflight-2jgc)
- Pure web cannot drive an independent external display (no Presentation API) and has no Web MIDI — [firt.dev](https://firt.dev/notes/pwa-ios/); [caniuse: Web MIDI](https://caniuse.com/midi)
- A WKWebView on the external non-interactive scene does render at native monitor resolution, with a WebKit fullscreen crash to work around — [iPadA16_Screen_Extend](https://github.com/UtsavMandal2022/iPadA16_Screen_Extend)
- Apps run from inside Swift Playground do not receive the external display — [iPadA16_Screen_Extend](https://github.com/UtsavMandal2022/iPadA16_Screen_Extend); [mutatingfunc blog](https://mutatingfunc.github.io/blog/2024-10-12-app-development-on-ipad/)
- Free Apple ID sideloading was unstable in Sep–Oct 2026 — [onejailbreak.com](https://onejailbreak.com/blog/free-apple-ids-hit-banned-provisioning-profile-error/)
- Xcode 27 is Apple-silicon only, ending the Hackintosh/VM route — [blakecrosley.com](https://blakecrosley.com/blog/xcode-27-drops-intel)
- Used Mac mini M1 asking prices in Mexico: about MXN 6,000–10,000 — [MercadoLibre](https://listado.mercadolibre.com.mx/mac-mini-m1)

### Inferences

**Ranking of development routes (how to build/install/debug)**
1. **Cloud CI (GitHub Actions or Codemagic) + paid Apple programme + TestFlight, with `pymobiledevice3` on Windows for logs/crashes/install.** Legitimate, stable, cheap. Fixed cost US$99/year. Friction: 10–25 minute loop, no debugger.
2. **Same as 1 plus a used Mac mini M1** (one-off about MXN 6,000–10,000). Not Mac-free, but the best value: debugger, Instruments, Metal frame capture, instant device installs. Recommend presenting this to the user as the "upgrade when the prototype proves the idea" step.
3. **Add xtool in WSL2 as a local compile/install accelerator.** Gives the AI agent compile errors in the laptop and USB installs without CI. Experimental on Windows, licence grey area, depends on private Apple APIs. Use if it works after a half-day trial; do not depend on it.
4. **Swift Playground on the iPad as a secondary on-device loop** for renderer and UI work (not for projector output, not for release).
5. **Free Apple ID + Sideloadly + unsigned CI IPAs**: acceptable for the first week of experiments before paying; not for sustained work or shows.
6. **Occasional cloud Mac (Scaleway M1, about €2.64/day)** for chores that need Xcode's UI. No access to the physical iPad.
7. **Hackintosh / macOS VM on the Y700**: do not pursue.

**Ranking of technology stacks**
1. **Native Swift (UIKit scene lifecycle + SwiftUI editor UI) + Metal/MetalKit + AVFoundation + CoreMIDI + Network.framework**, as a SwiftPM-structured app, shaders as runtime-compiled MSL or a prebuilt `.metallib`. Only stack where every hard requirement is a first-class platform API and where both screens share one GPU device.
2. **Web core (WebGL2/WebGPU + `<video>`/WebCodecs) inside a thin custom Swift shell** that owns the two scenes, MIDI, file import and keep-awake. Best Windows loop (~80%), instant reload on the iPad from the laptop. Risks: multi-video stability in mobile WebKit, two separate GPU contexts, 15%-of-disk origin storage unless files are served by the shell, weaker "pro" robustness.
3. **React Native + React Native WebGPU/Skia (Expo/EAS)** with a custom native module for the projector scene. JS hot reload from Windows; rendering/video libraries are beta as of October 2026.
4. **Unity** if the developer already knows it: strong Windows loop, but iOS second-display reports are mixed and the app is heavier.
5. **Rust + wgpu with a Swift shell**: sound, but the video-decode interop and quarterly wgpu breakage are too much for a solo first product.
6. Flutter, KMP/Compose, .NET MAUI, Godot, openFrameworks/Cinder/SDL: no advantage or a blocker for this app.

A sensible combined plan: prototype interaction and warp maths as a web page (testable in Chrome on Windows and in Safari on the iPad, zero build cost), while standing up the native pipeline in parallel; then build the product natively.

**Risks the first prototype must settle, in order**
1. **Pipeline proof (day 1–2):** a "hello Metal triangle" SwiftPM app goes from the Windows repo → CI → signed → TestFlight → iPad, with certificates created from Windows. Measure the real end-to-end minutes.
2. **Projector output on iPadOS 27:** the external non-interactive scene with the iOS 27 scene-accessory registration shows independent full-screen Metal content at the projector's native mode, while the iPad shows the editor; check behaviour on unplug/replug, on app backgrounding (falls back to mirroring), and that the output is not capped at the iPad's own resolution [OCT report of such a cap on an M1 Air].
3. **Performance budget on the M1 Air:** N simultaneous H.264/HEVC 1080p layers (find N) decoded by AVFoundation into Metal textures, composited with mesh warp and masks at a locked 60 fps on the external display, for 30+ minutes, watching `thermalState` and dropped frames. (Depth of this is the other researcher's topic; it is listed here because it decides the stack.)
4. **Debug loop:** `pymobiledevice3 syslog live`, `crash pull` and `developer dvt screenshot` working from Windows 10 against iPadOS 27, so the AI agent can read results itself; plus the on-screen HUD.
5. **Shader toolchain:** runtime `makeLibrary(source:)` vs `.metallib` built with Metal Developer Tools for Windows; confirm one works end to end without a Mac.
6. **xtool in WSL2 on Windows 10** (optional): can it build this package against the Xcode 27 SDK and install over USB to the iPad? Time-box to half a day.
7. **Swift Playground compatibility:** does the same `.swiftpm` open, build and run in Swift Playground 4.7 on the iPad (iOS 26 SDK vs code written for the iOS 27 scene-accessory API)? If not, drop that loop early.
8. **BC texture support** on this iPad (`supportsBCTextureCompression`) to decide whether HAP is ever on the table.
9. **Entitlements:** request the multicast entitlement early if Art-Net/sACN is in scope; confirm OSC-over-unicast and CoreMIDI work on a TestFlight build.
10. **Free vs paid signing:** confirm whether the chosen Apple ID is affected by the autumn-2026 free-account soft-bans before relying on sideloading for anything.

**Cost summary (sourced figures; MXN at an assumed, unverified 18–20 MXN/USD)**

| Item | Cost | Needed? |
|---|---|---|
| Apple Developer Program | US$99/yr (≈ MXN 1,800–2,000) | Yes for TestFlight/App Store; strongly advised from the start |
| GitHub Actions macOS | US$0 public; private ≈ 193 free min/month then US$0.062/min | Yes (or Codemagic) |
| Codemagic | 500 free M2 min/month, then US$0.095/min | Alternative/overflow |
| Sideloadly, pymobiledevice3, xtool | Free | Tools |
| Scaleway Mac mini M1 | €0.11/h, 24 h minimum (€2.64); €75/month | Occasional |
| AWS EC2 Mac M1 | ≈ US$15.60 minimum per rental | Not worth it |
| Expo EAS (if RN route) | 15 free iOS builds/month; US$19/month Starter | Only for route 3 |
| Unity Build Automation (if Unity) | 100 free Mac min/month, then US$0.07/min | Only for route 4 |
| Used Mac mini M1 (Mexico) | ≈ MXN 6,000–10,000 asking | Optional, highest value |

### Gaps
- None of the prototype risks above were tested; they are open questions by design.
- The ranking weights "robust and professional" above "fast iteration on Windows". If the user's priority is the reverse, stacks 1 and 2 swap.
- The assumption that an AI agent writes native Swift/Metal as competently as web code was not evaluated; without local compilation (xtool) the agent's error rate per CI round is the main schedule risk.
- Exchange rate and Apple's MXN pricing are unverified.
