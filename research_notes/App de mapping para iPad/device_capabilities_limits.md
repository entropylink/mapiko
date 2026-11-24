# Device capabilities and platform limits for a standalone real-time projection-mapping app: iPad MM9E3LL/A vs Lenovo Y700 (GTX 960M) — state as of 16 November 2026

Research date: 2026-11-16. Tags used below:
- **[DOC]** = vendor documentation or spec sheet read this session.
- **[3P]** = third-party measurement, review or developer report.
- **[ANEC]** = forum anecdote or vendor marketing claim.
- **[OCT]** = carried over from the October 2026 note (`crossplatform_architecture.md`), source not re-fetched this session.
- **[BK]** = researcher background knowledge, not verified this session (only appears under Inferences).

Several findings came from search-result summaries, not full page reads (Apple's developer doc page and the Hacknicity article would not render). Those are marked "(snippet)".

---

## Q1. What exactly is the iPad MM9E3LL/A?

### Takeaway
MM9E3LL/A is an **iPad Air (5th generation, 2022), Wi-Fi only, 64 GB, Blue**: Apple M1, 8 GB RAM, 10.9-inch 2360x1640 screen, USB-C at 10 Gb/s with native DisplayPort, no LiDAR, no Thunderbolt. It runs the current iPadOS 27 (27.2 as of late October 2026). The lookup is not ambiguous. The 64 GB storage is the tightest spec for a video app.

### Cited Findings
- [3P] Four independent retail/spec listings map MM9E3LL/A to iPad Air 5th gen, Wi-Fi, 64 GB, Blue — [Micro Center](https://www.microcenter.com/product/648003/apple-ipad-air-109-5th-generation-mm9e3ll-a-(early-2022)-blue?bvstate=pg%3A2%2Fct%3Ar&osfs=true&storeid=115); [Staples](https://www.staples.com/apple-ipad-air-10-9-tablet-64gb-wifi-5th-generation-blue-mm9e3ll-a/product_24526098); [Best Buy](https://www.bestbuy.com/product/apple-10-9-inch-ipad-air-5th-generation-m1-chip-wi-fi-64gb-blue/JJ8ZH9253G); [SellYourMac](https://www.sellyourmac.com/mac-product-guides/ipad/mm9e3ll-a-10-9-ipad-air-5-wifi-64gb.html)
- [3P] Identifiers for this configuration: model A2588, identifier iPad13,16, EMC 4041; introduced 8 March 2022 at $599 — [SellYourMac](https://www.sellyourmac.com/mac-product-guides/ipad/mm9e3ll-a-10-9-ipad-air-5-wifi-64gb.html)
- [ANEC] One eBay listing attaches "A14, 9.7-inch" to this part number. It contradicts every other source and is a listing error — [eBay](https://www.ebay.com/itm/396208922467)
- [DOC] Apple tech specs, iPad Air (5th generation) — [Apple Support 111887](https://support.apple.com/en-us/111887):
  - Chip: M1, 8-core CPU (4 performance + 4 efficiency), 8-core GPU, 16-core Neural Engine; 8 GB RAM.
  - Storage options: 64 GB or 256 GB.
  - Display: 10.9-inch IPS, 2360x1640 at 264 ppi, 500 nits, P3 wide colour, True Tone. The page states no refresh rate.
  - Cameras: 12 MP Wide rear (f/1.8, 4K video up to 60 fps); 12 MP Ultra Wide front (122 degrees, Center Stage). No LiDAR is listed.
  - Audio: dual microphones, stereo speakers.
  - Connector: "USB-C port with support for" charging, DisplayPort, and "USB 3 (up to 10Gb/s)"; "Native DisplayPort output over USB-C".
  - External display: "Supports one external display with up to 6K resolution at 60Hz".
  - AirPlay: "Up to 4K AirPlay for mirroring, photos, and video out".
  - Wireless: Wi-Fi 6 (802.11ax) 2x2 MIMO, Bluetooth 5.0.
  - Battery: 28.6 Wh; "up to 10 hours" of web or video.
  - Weight 461 g; 247.6 x 178.5 x 6.1 mm.
  - Operating ambient temperature: 0 to 35 °C.
- [DOC] The iPad Air (5th generation) is not in Apple's list of iPads that support Thunderbolt displays or Thunderbolt/USB4 accessories. For USB-C displays, Apple lists it at up to 6K "with Pro Display XDR" — [Apple Support 108894](https://support.apple.com/en-us/108894)
- [DOC] iPadOS 27 supports the iPad Air (4th generation) and iPad Air (5th generation) — [Apple: iPad models compatible with iPadOS 27](https://support.apple.com/guide/ipad/ipad-models-compatible-with-ipados-27-ipad213a25b2/27/ipados/27); [MacRumors, 8 Jun 2026](https://www.macrumors.com/2026/06/08/ipados-27-drops-support-for-a-wave-of-ipads/)
- [3P] The iPad Air 5 is shown on iPadOS 27.2, dated 26 October 2026 (snippet) — [Wikipedia: iPad Air (5th generation)](https://en.wikipedia.org/wiki/IPad_Air_(5th_generation))
- [3P] iPadOS 27 dropped five A12/A12X models. The Air line's floor is now A14 (Air 4) and M1 (Air 5). EveryMac rates M1 Airs "Mostly Compatible" (Apple Intelligence works, minus the largest on-device model) — [MacRumors](https://www.macrumors.com/2026/06/08/ipados-27-drops-support-for-a-wave-of-ipads/); [EveryMac](https://everymac.com/systems/by_capability/all-ipad-compatible-with-ipados-27.html)

### Inferences
- The brief assumed "iPadOS 26.x". The current generation is **iPadOS 27** (27.2). Design and test against 27, including the iPadOS 27 external-display API change in Q2.
- [BK] The Air 5 panel is 60 Hz (no ProMotion). Apple's spec page is silent on this, so it is unverified here.
- Remaining OS support: Apple has cut by chip generation (A12 dropped in 27, A14 kept). The A14-based Air 4 would be dropped before the M1 Air 5, so the Air 5 plausibly gets iPadOS 28 (2027) and likely more. Apple publishes no end date; this is a projection.
- 64 GB total (less after the OS) holds only a few hours of high-bitrate video. Plan for external USB-C storage or compact codecs (see Q4, Q5).
- No LiDAR means camera-assisted calibration must use structured light or feature detection with the 12 MP RGB camera only.

### Gaps
- Apple has no public part-number lookup page; the mapping rests on retailers and SellYourMac. The engraved model number (A2588) and Settings > General > About on the device would confirm it in seconds.
- Free space on the user's actual unit is unknown.

---

## Q2. How can a third-party app drive an external display on this iPad?

### Takeaway
The app gets exactly **one** external display, through a separate non-interactive window scene that it renders independently while the iPad screen stays the control surface. For a 1080p projector over HDMI this is the well-trodden path: Apple says apps appear on HDMI at 1080p60. Pixel-exact output at other resolutions or aspect ratios is not documented and has open bugs. The output dies when the app leaves the foreground or the iPad locks.

### Cited Findings
**API**
- [OCT] The only third-party role for independent content is `UIWindowSceneSessionRoleExternalDisplayNonInteractive`. The scene receives no touch, pointer or keyboard input. UIScreen connect/disconnect notifications were deprecated in iOS 16 — [Cindori](https://cindori.com/developer/swiftui-external-display-ios); [iPadA16_Screen_Extend](https://github.com/UtsavMandal2022/iPadA16_Screen_Extend)
- [OCT] From iOS/iPadOS 27 the app receives that scene "only after it registers a scene accessory" (`UIViewController.registerSceneAccessory(_:)` with `UISceneAccessory.externalNonInteractive(sceneConfiguration:)`). Apps built with the Xcode 27 SDK must use the UIScene lifecycle — [moonlight-ios PR #4](https://github.com/jamaikak/moonlight-ios/pull/4); [ExternalDisplayDemo](https://github.com/tangzzz-fan/ExternalDisplayDemo)
- [3P] The non-interactive role name arrived with Xcode 14 / iOS 16. When an app that provides such a scene is on the internal display, its full-screen non-interactive view replaces the Stage Manager UI on the external display (snippet; article returned HTTP 403 on fetch) — [Hacknicity, 2022](https://hacknicity.medium.com/external-display-support-versus-stage-manager-on-ipados-16-149e15dc700e)
- [DOC, archived] Apple's older guide: the external screen defaults to its `preferredMode`; to choose another, pick from `availableModes` and set the mode **before** attaching the window; a missing or unshown window gives a black screen — [Apple archive: Presenting Content on an External Display](https://developer.apple.com/library/archive/documentation/WindowsViews/Conceptual/WindowAndScreenGuide/UsingExternalDisplay/UsingExternalDisplay.html)
- [OCT] Creating a window for the external scene ends mirroring — [Capacitor issue #8648](https://github.com/ionic-team/capacitor/issues/8648)

**Resolution, refresh, aspect ratio**
- [DOC] Through HDMI adapters, "the Home Screen and apps appear on HDMI displays at 1080p and 60Hz"; during video playback the resolution switches to match content, up to 4K60 on the Air 5 with an HDMI 2.0 adapter — [Apple Support 108894](https://support.apple.com/en-us/108894)
- [DOC] HDR10 is supported on USB-C displays, with an SDR/HDR switch in Display & Brightness; HDMI 2.0 adapters can pass HDR10 and Dolby Vision — [Apple Support 108894](https://support.apple.com/en-us/108894)
- [ANEC] Black bars under plain mirroring come from the iPad's ~4:3 picture on a 16:9 display — [VirtualMacOniPad issue #33](https://github.com/nfzerox/VirtualMacOniPad/issues/33)
- [ANEC] Two shipping apps advertise bar-free full-screen output by using the display's native mode (typically 1920x1080). Vendor claims, no implementation detail — [XeOS blog](https://externaldisplayiphone.com/blog/iphone-external-display-no-black-bars/); [ScreenCommand](https://screencommand.app/)
- [OCT, ANEC] One report: an app's external output was capped at the iPad's own native resolution (2360x1640 on an iPad Air M1) — [moonlight-ios issue #634](https://github.com/moonlight-stream/moonlight-ios/issues/634)
- [ANEC] Extended (non-mirrored) mode needs a display that offers at least 1920x1080; below that only mirroring is offered. Some monitors that do offer 1080p still fall back to mirroring at odd modes such as 1280x1024. Reported for iPadOS 16.1 to 18.2 beta; Apple bug FB13576000 was still open — [Apple Developer Forums 767450](https://developer.apple.com/forums/thread/767450)
- [ANEC] Ultrawide: 3840x1200 worked from an M1 11-inch iPad Pro with Stage Manager (iPadOS 16 beta), with dropouts. An iPad Air 5 on iPadOS 16.4.1 gave a stretched, letterboxed picture on an ultrawide, and iPadOS has no aspect-ratio setting — [MacRumors forum](https://forums.macrumors.com/threads/ipad-and-ultrawide-external-displays.2347265/); [Apple Community 254848734](https://discussions.apple.com/thread/254848734)

**Stage Manager, mirroring, iPadOS 26/27**
- [OCT] Extended display arrived in iPadOS 16.2 for M-series iPads — [MacStories, 2022](https://www.macstories.net/stories/stage-manager-external-displays-finally/)
- [3P] Extended output is limited to M-series iPads, which includes the Air 5; the Air 4, base iPad and iPad mini only mirror. In iPadOS 26, extension also works in the new "Windowed Apps" mode, so Stage Manager is no longer required. The mirror switch is under Settings > Display & Brightness > Arrangement — [Switching to Mac](https://www.switchingtomac.com/connect-ipad-to-external-monitor-mirroring-vs-extended-display/); [Medium: external display with iPadOS 26](https://medium.com/tech-and-me/using-an-external-display-with-ipados-26-826bff93f596); [Apple Community 255640383](https://discussions.apple.com/thread/255640383)

**More than one external display**
- [DOC] "Supports one external display" — [Apple Support 111887](https://support.apple.com/en-us/111887)
- [3P] iPadOS and macOS use Single-Stream Transport only, so MST hubs and dual-HDMI adapters do not give two independent pictures — [Plugable KB](https://kb.plugable.com/docking-stations/is-this-usb-c-to-dual-hdmi-adapter-compatible-with-macos-ipados)
- [ANEC] Apple Community threads (2022–2025): one external display is a hard limit; docks pass one stream; DisplayLink adapters are dismissed as non-working on iPad — [thread 255965286](https://discussions.apple.com/thread/255965286); [thread 255606833](https://discussions.apple.com/thread/255606833); [thread 254302518](https://discussions.apple.com/thread/254302518)

**Background, lock, keep-awake**
- [3P] Metal work submitted while the app is in the background fails with `kIOGPUCommandBufferCallbackErrorBackgroundExecutionNotPermitted` (MTLCommandBufferError code 7). Engines pause their render loop on resign-active — [react-native-skia issue #4290](https://github.com/wcandillon/react-native-skia/issues/4290); [UntoldEngine PR #1391](https://github.com/untoldengine/UntoldEngine/pull/1391); [Apple Developer Forums 691805](https://developer.apple.com/forums/thread/691805)
- [3P] iOS 26 "Background GPU Access" is an entitlement for `BGContinuedProcessingTask` (exports and similar), not display rendering. A developer reported it unavailable on an M1 iPad Pro in the iOS 26 beta — [Apple Developer Forums 794072](https://developer.apple.com/forums/thread/794072); [Apple Developer Forums 816774](https://developer.apple.com/forums/thread/816774)
- [ANEC] When the iPad auto-locks, the external monitor goes off too; replies call this intended and not user-configurable (iPadOS 13 era) — [Apple Community 251046736](https://discussions.apple.com/thread/251046736); [Apple Community 255548336](https://discussions.apple.com/thread/255548336)
- [DOC] An attached external display can extend the time before auto-lock; Auto-Lock is user-configurable — [Apple: Keep the iPad display on longer](https://support.apple.com/guide/ipad/keep-the-ipad-display-on-longer-ipad11dbabaf/ipados)
- [3P] `isIdleTimerDisabled` is the app-level keep-awake flag. Guided Access, Low Power Mode and MDM policy can override it; an iOS 12 Guided Access bug ignored it — [Heel PR #18](https://github.com/ATechAdventurer/Heel/pull/18); [The Room Display, 2026](https://www.theroomdisplay.com/blog/ipad-screen-keeps-going-dark-2026/); [Apple Developer Forums 109273](https://developer.apple.com/forums/thread/109273)

### Inferences
- For the target case (one 1080p projector on HDMI), the external scene should come up at 1920x1080 at 60 Hz. This follows from Apple's "apps appear at 1080p and 60Hz" plus the vendor claims of bar-free native-mode output. It must be confirmed on the real iPad and projector by logging `UIScreen.availableModes` and drawing a 1-pixel border test pattern.
- Do not promise 4K app output. Apple documents 4K60 over HDMI only for video playback that switches modes. Whether a Metal scene can select a 3840x2160 mode on the Air 5 is unverified.
- Projectors with native 1280x800 (WXGA) or 1024x768 are a risk: reports say sub-1080p displays may get mirroring only or odd modes. The app needs a fallback (render into whatever mode is given and scale) and a clear on-screen report of the actual output mode.
- The external scene is tied to the app being foreground and the iPad unlocked. Show mode must set `isIdleTimerDisabled = true`, and the operator should set Auto-Lock to Never and use Guided Access to block accidental app switches, notifications and the home gesture.
- [BK] `UIScreen.overscanCompensation` exists to deal with TV overscan; set it to no scaling for pixel-accurate output. Not verified this session.
- [BK] Frame pacing on the external display should use a `CADisplayLink` created from the external scene's screen, or `CAMetalDisplayLink`. Not verified this session.

### Gaps
- Apple's current article "Presenting content on a connected display" would not render, so the iPadOS 27 scene-accessory details rest on the October note's third-party quotes.
- No documentation states which `UIScreenMode`s the Air 5 offers over HDMI, or whether mode selection still works on iPadOS 27.
- No source describes what the external scene shows if the user puts a second app on screen in Windowed Apps / Stage Manager while the mapping app is running.
- Lock-screen behaviour is documented only by old user reports (iPadOS 13).

---

## Q3. Wired vs wireless output

### Takeaway
Use wired HDMI through a USB-C adapter or hub with power passthrough. Apple's own A2119 adapter gives HDMI 2.0, 4K60-capable output on the Air 5 and has a charge-through port. AirPlay adds roughly 80–200 ms on good Wi-Fi and more under congestion, which is acceptable for ambient visuals but not for audio-synced or interactive mapping.

### Cited Findings
- [DOC] With a USB-C to HDMI 2.0 adapter or the Digital AV Multiport Adapter, the iPad Air (5th generation) outputs up to 4K at 60 Hz; the Air 4 is limited to 4K30 — [Apple Support 108894](https://support.apple.com/en-us/108894)
- [3P] Apple USB-C Digital AV Multiport Adapter: model A2119 (2019) is HDMI 2.0 / 4K60 with HDR; the older A1621 is HDMI 1.4b / 4K30. Ports: HDMI, USB-A, and a USB-C port for charging only — [Apple Wiki](https://apple.fandom.com/wiki/USB-C_Digital_AV_Multiport_Adapter); [Beetstech](https://beetstech.com/product/apple-usb-c-digital-av-multiport-adapter-a2119)
- [ANEC] One user reported passthrough charging failing when the adapter was fed from a Dell hub instead of a charger — [MacRumors forum](https://forums.macrumors.com/threads/ipad-air-pro-4k-60hz-hdmi-output.2376242/)
- [DOC] "Some USB-C displays can also charge your iPad while it's connected"; hubs, docks, storage, audio interfaces, MIDI devices and USB-Ethernet adapters are supported on the USB-C port — [Apple Support 108894](https://support.apple.com/en-us/108894)
- [DOC] AirPlay output goes up to 4K — [Apple Support 111887](https://support.apple.com/en-us/111887)
- [3P, low quality] AirPlay mirroring latency figures: 80–120 ms on clean 5 GHz Wi-Fi, about 160 ms under congestion; another guide says 100–200 ms. None is an independent lab measurement — [Alibaba lifetips](https://lifetips.alibaba.com/tech-efficiency/airplay-vs-chromecast-which-has-less-mirroring-delay); [1001TVs, 2026](https://www.1001tvs.com/how-to-play-mobile-games-on-tv-with-low-latency-2026-guide/)
- [3P] iPhone mirroring audio delay is typically 200–300 ms, within a 100–500 ms span — [AirBeamTV](https://www.airbeam.tv/why-does-iphone-screen-mirroring-audio-lag-behind-video-content/)
- [ANEC] Lazy Lighting supports both HDMI adapters and AirPlay to the projector — [Lazy Lighting on the App Store](https://apps.apple.com/us/app/lazy-lighting/id6751762579)

### Inferences
- At 60 fps, 80–200 ms is 5–12 frames of delay, plus compression artefacts and Wi-Fi dropouts. Treat AirPlay as a convenience mode with a visible "not for sync-critical shows" label, and wired HDMI as the supported pro path.
- A single USB-C port must carry video, power and any USB devices (MIDI, audio, Ethernet, SSD). A powered hub with HDMI 2.0 and USB-C PD input is effectively mandatory for shows longer than the battery allows.
- [BK] On a non-Thunderbolt USB-C port, a hub that uses all four high-speed lanes for DisplayPort leaves USB data at USB 2.0 speed (480 Mb/s); hubs that use two lanes keep USB 3 but halve DisplayPort bandwidth (still enough for 1080p60). This affects reading large media from an SSD on the same hub. Not verified this session.
- [BK] Many cheap USB-C HDMI adapters are HDMI 1.4 (4K30). That does not matter for 1080p60 projectors.

### Gaps
- No rigorous AirPlay latency measurement from an iPad to an AirPlay projector or Apple TV was found.
- No wattage figure for charge-through on A2119 or typical hubs versus the iPad's draw under full GPU load.

---

## Q4. GPU, video decode, memory, thermals and battery on the M1 iPad Air

### Takeaway
The M1 GPU has ample headroom for a single 1080p60 output with several video layers; M1 hardware has been shown playing six 4K60 HAP movies under Metal on a Mac. The practical limits on this iPad are (1) sustained performance drops to roughly two-thirds of peak when the GPU is saturated for 20 minutes, (2) the M1 has hardware decode for H.264/HEVC only, with no ProRes or AV1 engine, (3) HAP needs BC textures, which Apple guarantees only from Apple9 and leaves as a runtime check on M1 iPads, and (4) app memory is capped far below 8 GB.

### Cited Findings
**Metal**
- [DOC] A14 and M1 are in Metal GPU family Apple7 and support Metal 3 and Metal 4 (snippet of Apple's table) — [Apple Metal Feature Set Tables](https://developer.apple.com/metal/Metal-Feature-Set-Tables.pdf)
- [3P] Notebookcheck rates the M1's GPU at up to 2.6 TFLOPS — [Notebookcheck: Apple M1](https://www.notebookcheck.net/Apple-M1-Processor-Benchmarks-and-Specs.503613.0.html)

**HAP / BC textures**
- [DOC, OCT] "Some GPU devices in the Apple7 and Apple8 families support BC texture compression in iPadOS"; check `MTLDevice.supportsBCTextureCompression` (iOS 16.4+); every GPU supports BC from Apple9 — [Apple Metal Feature Set Tables](https://developer.apple.com/metal/Metal-Feature-Set-Tables.pdf)
- [3P] Community ports state that A17 Pro and newer plus "some" M1/M2 iPads sample BC, and that A15/A16 iPads do not — [ARMSX2 PR #753](https://github.com/ARMSX2/ARMSX2/pull/753); [NX2Apple PR #446](https://github.com/LNPANDY/NX2Apple/pull/446); [Theft4 PR #5](https://github.com/KoreanSeats1/Theft4/pull/5)
- [3P] nxnative lists "an M1 iPad or an A17 Pro iPhone" as the minimum hardware for its BC-textured content — [nxnative platforms](https://nxnative.org/platforms/)
- [3P] MoltenVK 1.2.4 added BC on iOS, conditional on OS 16.4+ and a capable GPU — [MoltenVK What's New](https://github.com/KhronosGroup/MoltenVK/blob/main/Docs/Whats_New.md)
- [3P] HAP-on-iOS status, October 2026: TrussC's HAP add-on failed on iOS because its sokol_gfx layer enabled BC only on macOS. The fix gates BC1–BC7 on the device's runtime report; on-device playback was still listed as unverified — [TrussC issue #645](https://github.com/TrussC-org/TrussC/issues/645); [TrussC PR #674](https://github.com/TrussC-org/TrussC/pull/674)
- [3P] Vidvox hap-in-avfoundation and its forks target macOS (OpenGL/CGL test app; a fork adds Metal and BC7). No iOS target is mentioned — [Vidvox test app source](https://github.com/Vidvox/hap-in-avfoundation/blob/master/HapInAVF%20Test%20App/HapInAVFTestAppDelegate.m); [flexvisual fork](https://github.com/flexvisual/hap-in-avfoundation)
- [3P] On an M1 Mac, a tester reported six simultaneous 4K60 HAP movies playing flawlessly through a Metal app — [Vidvox hap-in-avfoundation PR #36](https://github.com/Vidvox/hap-in-avfoundation/pull/36)
- [DOC] A HAP player is two steps, demux then second-stage decompress, after which compressed frames go straight to the GPU — [hap.video developers](https://hap.video/developers)

**Hardware video decode**
- [3P] The base M1 has one H.264/HEVC decode engine and one encode engine, and no ProRes engine; ProRes acceleration starts with M1 Pro — [Softron: Apple Silicon hardware accelerators](https://softron.zendesk.com/hc/en-us/articles/11209248309020-About-Apple-Silicon-Computers-Hardware-Accelerators)
- [3P] No M1 or M2 chip has AV1 hardware decode; it starts with A17 Pro and M3 — [AV1 on Apple Silicon](https://salivity.github.io/av1/article/apple-silicon-av-1-hardware-decode-support); [Forasoft: AV1 in 2026](https://www.forasoft.com/learn/video-encoding/articles/av1-state-2026)
- [ANEC] LumaFusion evidence (pre-M1 iPads): the developer claimed real-time 4K on all six video tracks at the 2.0 launch (2019); a user stacked five 4K layers at 120 Mb/s on an iPad Pro without stutter; an older test put the limit at three 4K50 layers — [Cult of Mac](https://www.cultofmac.com/news/lumafusion-2-adds-12-track-video-and-external-monitor-support); [DPReview forum](https://www.dpreview.com/forums/threads/iphone-and-lumafusion-amazing.4411956/); [CineD](https://www.cined.com/fast-video-editing-ipad-pro-lumafusion/)
- [DOC] LumaFusion's App Store listing: six video/graphics tracks plus six audio tracks, with smooth 4K ProRes and HDR playback — [LumaFusion on the App Store](https://apps.apple.com/us/app/lumafusion/id1062022008)

**Memory**
- [3P] On M1 iPad Pros (8 GB and 16 GB), apps were limited to about 5 GB each on iPadOS 14, and killed on exceeding it — [9to5Mac, May 2021](https://9to5mac.com/2021/05/28/ipad-pro-ram-limits/); [MacRumors, May 2021](https://www.macrumors.com/2021/05/28/ipados-limits-app-ram-even-on-m1-ipad-pro/)
- [ANEC] With the `com.apple.developer.kernel.increased-memory-limit` entitlement, about 6 GB is reported usable on 8 GB iPads; another guide says 5.0 → about 5.8 GB — [NX2Apple issue #755](https://github.com/LNPANDY/NX2Apple/issues/755); [Lapis](https://lapis.lvrpiz.com/en/blog/best-local-ai-app-for-ipad)
- [ANEC] Lower figures exist: 3,500 MB on an 8 GB iPad Pro (sideloaded UTM), about 3.3 GB before a jetsam event (sideloaded, entitlement possibly stripped) — [UTM issue #3982](https://github.com/utmapp/UTM/issues/3982); [NX2Apple issue #755](https://github.com/LNPANDY/NX2Apple/issues/755)
- [3P] Jetsam acts on resident size; one write-up recommends tracking `resident_size` — [Zenn: memory entitlements](https://zenn.dev/mtfum/articles/ios_memory_entitlements?locale=en)

**Sustained load and heat**
- [3P] 3DMark Wild Life Extreme on the iPad Air 5: about 4,878 points (UL aggregate), 5,045 for "M1 iPad" generally (about 30 fps) — [UL Benchmarks](https://benchmarks.ul.com/hardware/tablet/Apple+iPad+Air+(2022)+review); [Nanoreview](https://nanoreview.net/en/soc/apple-m1-ipad)
- [3P] 20-minute stress test on the Air 5: frame rate fell from 29.7 fps to 20 fps, a stability of 67.4%. Performance steps down sharply after the first loop, slides until about loop five, then stays flat — [Notebookcheck iPad Air 5 review](https://www.notebookcheck.net/Apple-iPad-Air-5-2022-Review-Many-Yays-Few-Nays.610447.0.html); [Notebookcheck iPad Air 11 (2024) comparison](https://www.notebookcheck.net/Apple-iPad-Air-11-2024-Gen-6-review-The-powerful-Apple-tablet-with-an-identity-crisis.841801.0.html)
- [3P] UL aggregate stability: 72% in Wild Life Extreme, 70% in Wild Life Unlimited, 98% in the lighter standard Wild Life — [UL Benchmarks](https://benchmarks.ul.com/hardware/tablet/Apple+iPad+Air+(2022)+review)
- [DOC] Apple's operating ambient range is 0 to 35 °C — [Apple Support 111887](https://support.apple.com/en-us/111887)

**Battery**
- [DOC] 28.6 Wh, "up to 10 hours" of web or video use — [Apple Support 111887](https://support.apple.com/en-us/111887)

### Inferences
- **Throttling rule of thumb**: a workload that saturates the GPU loses about a third of its frame rate within roughly five minutes and then holds. A workload that leaves headroom (the standard Wild Life case, 98% stable) does not throttle. Size the show so the steady-state GPU load stays under about 60% of peak, and the app holds 60 fps indefinitely at room temperature.
- A 1080p output is 2.07 MP per frame, about half the pixels of the iPad's own 2360x1640 screen (3.87 MP). The M1 renders a demanding 4K-class game scene (Wild Life Extreme renders at 3840x2160) at about 30 fps, so compositing 8 textured, warped quads at 1080p60 is a small fraction of GPU capacity. Decode and memory bandwidth, not shading, will be the first limit.
- **Hardware decode budget**: no source gives a session count for the M1. The LumaFusion reports (5–6 concurrent 4K streams on older A12X-class iPads) suggest 4–8 concurrent 1080p H.264/HEVC streams are realistic on M1, but this must be benchmarked on the device. ProRes on this iPad decodes on the CPU, so avoid it as a show codec. Avoid AV1 entirely.
- **HAP is plausible but not guaranteed** on this iPad. M1 Macs support BC and several projects treat M1 iPads as BC-capable, but Apple's wording is "some" Apple7 devices. The app must query `supportsBCTextureCompression` at launch and have a fallback: transcode on import to HEVC/H.264 (hardware) or to an ASTC-based intra format [BK]. A two-line test on the user's iPad settles this.
- **Memory budget**: plan for a resident footprint under about 3 GB so the app survives every reported limit, and request the increased-memory-limit entitlement for margin. A decoded 1080p BGRA frame is 8.3 MB and a 4K one 33 MB (arithmetic), so frame queues for 8 layers must be short (2–3 frames each).
- [BK] HAP files are roughly an order of magnitude larger than H.264/HEVC at the same resolution, which collides with 64 GB of storage. On this unit HEVC/H.264 should be the default show codec and HAP an option for media on an external SSD.
- Battery: Apple's 10 hours is for light use. Under continuous decode, GPU and external display load the runtime will be much shorter, and a hot, charging iPad throttles more. Power passthrough is required for long shows; expect extra heat while charging [BK].
- Warm venues: the device is specified to 35 °C ambient. Outdoor summer shows, direct sun or sitting on top of a projector exhaust will push it into thermal throttling or the temperature warning screen [BK]. The app should watch `ProcessInfo.thermalState` and shed load (drop layer resolution, cap effects) before frames drop.

### Gaps
- No verified result for `supportsBCTextureCompression` on an iPad Air 5 specifically.
- No measured count of concurrent VideoToolbox/AVPlayer hardware decode sessions on M1 under iPadOS 27.
- No measured power draw, battery runtime or surface temperature for this iPad under sustained GPU plus external-display load.
- No current (iPadOS 27) jetsam limit measurement for an 8 GB iPad; all figures are 2021–2025 reports that disagree.

---

## Q5. I/O for a pro mapping app on iPadOS

### Takeaway
MIDI, USB audio, Ethernet, external storage and NDI are all available to a third-party iPad app. Networked lighting protocols work only while the app is in the foreground and need an Apple-granted multicast entitlement. The camera can be used for calibration while the external scene is live, as long as the app is the only foreground app.

### Cited Findings
- [DOC] The USB-C port supports external storage, hubs and docks, audio interfaces and MIDI devices, USB-to-Ethernet adapters and cameras — [Apple Support 108894](https://support.apple.com/en-us/108894)
- [DOC] Built-in audio input: dual microphones — [Apple Support 111887](https://support.apple.com/en-us/111887)
- [ANEC] Lazy Lighting ships MIDI Learn for hardware controllers on iPad, showing CoreMIDI control is practical in this app class — [Lazy Lighting on the App Store](https://apps.apple.com/us/app/lazy-lighting/id6751762579)
- [OCT] sACN multicast and Art-Net broadcast need the restricted `com.apple.developer.networking.multicast` entitlement (request form) plus the Local Network prompt — [Apple: multicast networking](https://developer.apple.com/news/?id=0oi77447); [TN3179](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)
- [OCT] Apple DTS, 2026: there is no supported way to keep UDP running in the background; receive stops about 30 seconds after the screen locks — [Apple Developer Forums 822012](https://developer.apple.com/forums/thread/822012)
- [DOC] NDI on iOS: finding, sending and receiving are supported; the Xcode project needs a Bonjour entry `_ndi._tcp.` and local networking enabled — [NDI docs: Platform Considerations](https://docs.ndi.video/all/developing-with-ndi/sdk/platform-considerations)
- [3P] Shipping iPad apps with NDI: Mavis Camera (Full NDI and HX3, bidirectional, $29.99 unlock), NDICam, and VS - Visual Synthesizer (NDI send) — [CineD on Mavis](https://www.cined.com/mavis-camera-app-introduces-advanced-ndi-hx3-support-for-ios-workflows/); [NDICam](https://apps.apple.com/us/app/ndicam/id1074065391?ls=1); [Imaginando VS](https://www.imaginando.pt/products/vs-visual-synthesizer)
- [OCT] NDI SDK terms changed in April 2026 (6.2.1); an exclusion clause naming iOS and Android may require a commercial agreement — [NDI SDK licensing](https://docs.ndi.video/all/developing-with-ndi/sdk/licensing); [NDI SDK License Agreement PDF](https://downloads.ndi.tv/SDK/NDI_SDK/NDI%20SDK%20License%20Agreement.pdf)
- [DOC] Camera: `AVCaptureSession` is interrupted with reason `videoDeviceNotAvailableWithMultipleForegroundApps` because by default "the session may only be run if your app occupies the full screen". The `com.apple.developer.avfoundation.multitasking-camera-access` entitlement with `isMultitaskingCameraAccessEnabled` lifts this on supported systems — [Apple entitlement doc](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.avfoundation.multitasking-camera-access); [Apple Developer Forums 785206](https://developer.apple.com/forums/thread/785206); [Apple Developer Forums 710193](https://developer.apple.com/forums/thread/710193)
- [DOC] iPadOS 17 added external (USB) camera support, demonstrated alongside Stage Manager's external display — [WWDC23 session 10106](https://developer.apple.com/videos/play/wwdc2023/10106)

### Inferences
- OSC over UDP unicast to a known IP needs only the Local Network permission; Art-Net broadcast and sACN multicast additionally need the entitlement. All of it stops when the app is backgrounded. This matches the show-mode rule from Q2: the app must stay foreground.
- Camera-assisted calibration (the iPad's rear camera looks at the projection while the app shows patterns on the external scene) is a single-app, foreground use, so the default camera rules should allow it. No source tests this exact combination; verify early.
- [BK] CoreMIDI covers USB class-compliant controllers, Bluetooth LE MIDI and Network (RTP) MIDI. Class-compliant USB audio interfaces work through AVAudioSession without drivers. Not verified this session.
- [BK] Large media: the app can open files in place from an external drive or iCloud Drive through the document picker with security-scoped bookmarks, and can be document-based (UIDocument / file packages). External drive access is lost if the drive or hub disconnects, so show media should be copied or at least preflighted. Not verified this session.
- NDI on iPad is technically proven by shipping apps, but the licence position for a new commercial iOS app must be confirmed with NDI in writing before committing.
- With one USB-C port, a typical show rig is: powered hub → HDMI to projector + PD charger + USB MIDI controller (+ Ethernet or SSD). Hub quality becomes a reliability item.

### Gaps
- No source tested camera capture and an external non-interactive scene together on an M1 iPad.
- CoreMIDI Bluetooth, USB audio and Files/external-drive behaviours were not re-verified against Apple documentation this session.

---

## Q6. Which pro features are impossible, impractical or approximable on this iPad?

### Takeaway
Native multi-projector output is impossible: one external display, single-stream transport. Syphon/Spout do not exist on iPadOS. The only route to several projectors is one wide signal cut up by an external splitter, and iPad support for the required wide modes is unproven and has contrary reports.

### Cited Findings
- [DOC] One external display only — [Apple Support 111887](https://support.apple.com/en-us/111887)
- [3P] No MST on iPadOS — [Plugable KB](https://kb.plugable.com/docking-stations/is-this-usb-c-to-dual-hdmi-adapter-compatible-with-macos-ipados)
- [OCT] Syphon is a macOS framework and Spout is Windows-only — [Syphon-Framework](https://github.com/Syphon/Syphon-Framework); [Spout2](https://github.com/leadedge/Spout2)
- [DOC] Matrox TripleHead2Go top modes are 5760x1080 (3 x 1080p) and 3840x1200 (2 panels). A datasheet footnote restricts the widest modes to supported Windows systems — [Matrox datasheet](https://video.matrox.com/wp-content/uploads/2026/08/en_triplehead2go_analogue_datasheet.pdf)
- [3P] The splitter presents itself to the source as one extra-wide monitor — [Wikipedia: Matrox GXM](https://en.wikipedia.org/wiki/Matrox_Graphics_eXpansion_Modules)
- [ANEC] Datapath Fx4 is configured once over USB and then accepts driverless sources (hardware players) whose signal matches its input spec — [Troikatronix forum](https://community.troikatronix.com/topic/5719/matrox-th2go-3x1-datapath-fx4-4x1-6x1-8x1)
- [ANEC] iPad and wide modes: 3840x1200 worked from an M1 iPad Pro (with glitches); an iPad Air 5 showed a stretched, letterboxed picture on an ultrawide; iPadOS offers no custom-resolution or aspect control — [MacRumors forum](https://forums.macrumors.com/threads/ipad-and-ultrawide-external-displays.2347265/); [Apple Community 254848734](https://discussions.apple.com/thread/254848734)
- [ANEC] Lazy Lighting's own developer points large multi-projector productions to desktop tools — [Lazy Lighting: projection mapping software](https://lazylighting.com/projection-mapping-software)

### Inferences
| Feature | Status on this iPad | Basis |
|---|---|---|
| 2+ independent projector outputs | Impossible natively | Apple spec; SST only |
| Multi-projector via wide output + splitter | Unproven; treat as experimental | No tested iPad + Fx4/TH2Go report; mixed ultrawide anecdotes |
| 2 projectors from a 1080p signal split in halves (2 x 960x1080) | Works in principle with any splitter that crops a 1080p input, at half resolution each | Inference; needs a splitter with crop/video-wall mode |
| Syphon / Spout texture sharing | Impossible (no such framework; apps are sandboxed) | [OCT] sources |
| NDI in/out as the inter-app/inter-device video link | Possible, licence to confirm | Q5 |
| Output while backgrounded or locked | Impossible | Q2 |
| Touch or pointer input on the projector output | Impossible (non-interactive scene) | [OCT] |
| Art-Net/sACN LED output | Possible in foreground, with entitlement | Q5 |
| Laser ILDA output | No source found; [BK] would need a network DAC (e.g. Ether Dream-class) driven over UDP/TCP, since iPadOS has no driver model for USB laser DACs | [BK] |
| Genlock / frame-lock | Impossible (no hardware) | [BK] |
| Edge blending across projectors | Only meaningful with the splitter route | Inference |
| 4K mapping output | Unverified for app-rendered content | Q2 |

- A wide mode such as 3840x1080 at 60 Hz is within the port's bandwidth [BK]; the open question is whether iPadOS accepts the mode from the splitter's EDID and hands the app a matching `UIScreenMode`. Only a hardware test answers that.

### Gaps
- No report of an iPad driving a TripleHead2Go, Datapath Fx4 or cheap HDMI video-wall splitter was found.
- ILDA/laser on iPadOS was not researched.

---

## Q7. Evidence from existing iPad apps

### Takeaway
Shipping apps prove the core concept (independent projector output from an iPad with corner-pin, bending, masks, MIDI) and show M-series iPads handling 8 generative layers at up to 4K60. No iPad app found offers MadMapper-level depth; the field is either simple (Lazy Lighting) or stale (TouchViZ, DynaMapper).

### Cited Findings
- [DOC] Lazy Lighting (iPhone/iPad): projector shows only the visuals while controls stay on the iPad; corner-drag alignment, edge bending for curved shapes, masks and cutouts; sources are video, photos, live camera, drawings and generative visuals; HDMI or AirPlay; MIDI Learn. Free tier watermarks output and cannot save; Pro is $9.99 to $129.99 (monthly to lifetime) — [App Store](https://apps.apple.com/us/app/lazy-lighting/id6751762579)
- [ANEC] Lazy Lighting positions itself for single-projector portable rigs — [lazylighting.com](https://lazylighting.com/projection-mapping-software)
- [DOC] VS - Visual Synthesizer (Imaginando): up to eight layers over a background, output up to 4K at 60 fps, NDI send; iOS 17 minimum. HDMI output arrived on iOS in v1.0.2 (June 2021) — [Imaginando](https://www.imaginando.pt/products/vs-visual-synthesizer); [App Store](https://apps.apple.com/us/app/id1560330289); [Loopy Pro forum](https://forum.loopypro.com/discussion/comment/971033/)
- [DOC] TouchViZ (Hexler): two video channels, three effect slots, 1080p added as a custom output resolution, output over Digital AV adapters or AirPlay; last version 1.3.5 from late 2018; $9.99 — [TouchViZ manual](https://hexler.net/touchviz/manual); [App Store](https://apps.apple.com/us/app/touchviz/id486139371)
- [3P] GoVJ: two-channel mixer with crossfade, 720p/1080p output, Digital AV adapter or AirPlay — [docoptic](https://docoptic.com/category/apps-utilities/); [Immerground: best VJ apps for iPad 2026](https://immerground.com/blog/best-vj-apps-for-ipad)
- [3P] Other iPad mapping apps named in roundups: DynaMapper (keystone and mesh warp, described as dated), Optoma Projection Mapper, Reality Augmenter, ILW Light Mapper. TouchViZ is classed as a mixer without mesh warping — [videomapping.store](https://videomapping.store/projection-mapping-app/); [Lazy Lighting blog](https://lazylighting.com/en/blog/best-free-projection-mapping-apps-ios)
- [ANEC] Takete: a forum user praises its HDMI output and loop grid; no specs found — [Loopy Pro forum](https://forum.loopypro.com/discussion/comment/971033/)

### Inferences
- The gap the user describes is real: nothing found combines Lazy Lighting's ease with layered video, mesh warp, masks per surface, saved multi-scene projects, and pro I/O (OSC, Art-Net, NDI).
- Roundup sources are weak: findmyprojector.com is reported to belong to the Lazy Lighting team, and several comparisons are on Lazy Lighting's own blog.
- VS shows 8 shader layers at high resolution are viable on iPad GPUs. It is generative (shader) content, not 8 decoded video streams, so it does not validate the video-decode budget.

### Gaps
- No performance data for any of these apps on an M1 iPad Air.
- Lazy Lighting's layer limits, supported codecs and output resolution were not found.
- Synesthesia and Videosync were not found on iPad in this search; Resolume and MadMapper have no iPad version [BK].

---

## Q8. What exactly is the Lenovo Y700 with a GTX 960M?

### Takeaway
It is almost certainly a Lenovo ideapad Y700-15ISK (or 17ISK) from 2015–2016: Core i7-6700HQ, GTX 960M (GM107, 2 GB or 4 GB) with Intel HD 530 in an Optimus arrangement, one HDMI 1.4 output (4K30 / 1080p60), 2.6 kg. It cannot officially run Windows 11, Windows 10 is out of support, and NVIDIA gives it security-only drivers until October 2028.

### Cited Findings
- [DOC] Lenovo PSREF, ideapad Y700 (15-inch) — [PSREF PDF](https://psref.lenovo.com/syspool/Sys/PDF/Lenovo_Laptops/ideapad_Y700_15/ideapad_Y700_15_Spec.PDF):
  - CPU: i7-6700HQ, 4 cores / 8 threads, 2.6 GHz base, 3.5 GHz turbo, 6 MB cache; HM170 chipset.
  - Memory: up to 16 GB DDR4-2133, two SO-DIMM slots.
  - Graphics: Intel HD Graphics 530 plus GeForce GTX 960M with 2 GB or 4 GB.
  - External output: HDMI, maximum 3840x2160 at 30 Hz.
  - Ports: 2 x USB 3.0, 1 x USB 2.0 (charging-capable), RJ-45 Ethernet, audio combo jack, 4-in-1 card reader. No DisplayPort, USB-C or Thunderbolt.
  - Display: 15.6-inch FHD IPS (250 nits) or UHD IPS (300 nits).
  - Weight 2.6 kg with the 4-cell battery.
- [3P] Lenovo's support site lists the port as HDMI 1.4 (relayed by a responder) — [Intel Community](https://community.intel.com/t5/Graphics/How-to-get-4K-60hertz-from-HDMI-1-4/td-p/710058)
- [3P] GTX 960M: Maxwell GM107 (N16P-GX), 28 nm, 640 shaders, GDDR5 up to 4 GB, DirectX 12 at feature level 11_0, OpenGL 4.5, about 60 W, no HDMI 2.0 — [Notebookcheck GTX 960M](https://www.notebookcheck.net/NVIDIA-GeForce-GTX-960M.138006.0.html)
- [3P] Notebookcheck tags the Y700 80NW's 4 GB card as Optimus — [Notebookcheck Y700-15ISK 80NW](https://www.notebookcheck.net/Lenovo-Ideapad-Y700-15ISK-80NW.156669.0.html)
- [ANEC] HDMI appears to be wired to the Intel GPU: on Linux the HDMI connector enumerates beside the internal panel with no NVIDIA driver loaded; a Windows owner saw the external monitor listed in Intel's control panel — [Linux Mint forum](https://forums.linuxmint.com/viewtopic.php?p=1992865); [Tom's Guide forum](https://forums.tomsguide.com/threads/question-about-external-monitors-and-graphics-cards-in-laptops-lenovo-15-isk-gtx-960m.508927/)
- [3P] Noise: 30.4–33.3 dB(A) idle, 41.4–47.0 dB(A) under high load; internal averages 76 °C CPU and 72 °C GPU; battery runtime under load 1.5 hours on the 60 Wh pack — [Notebookcheck Face Off](https://www.notebookcheck.net/Face-Off-Lenovo-Ideapad-Y700-15ISK-vs-Gigabyte-P55W-v5-vs-Dell-XPS-15-9550.160950.0.html)
- [3P] Other battery figures when new: 381 minutes in a light test; about two hours gaming — [LaptopMedia](https://laptopmedia.com/review/lenovo-y700-review-major-overhaul-of-the-popular-gaming-hit-lenovo-y50/); [GottaBeMobile](https://www.gottabemobile.com/lenovo-ideapad-y700-15isk-review/)
- [DOC] Windows 11: the i7-6700HQ is not on Microsoft's supported list (support starts at Intel 8th gen, plus part of 7th); Microsoft staff say the list is frozen — [Microsoft Q&A 735111](https://learn.microsoft.com/en-us/answers/questions/735111/why-windows-11-does-not-support-intel-core-i7-6700); [Microsoft Q&A 3915800](https://learn.microsoft.com/en-us/answers/questions/3915800/why-my-intel-core-i7-6700hq-is-not-supported-by-wi)
- [ANEC] A registry bypass for unsupported CPUs stopped working with Windows 11 24H2 according to one answerer; other unofficial install routes were still described in June 2025 — [Microsoft Tech Community](https://techcommunity.microsoft.com/discussions/windows11/windows-11-cpu-compatibility---intel-core-i7-6700hq/4421867/replies/4422602)
- [3P] Windows 10 support ended in October 2025; Extended Security Updates for consumers ran to October 2026 — [How-To Geek](https://www.howtogeek.com/chrome-will-keep-working-on-windows-10-but-not-forever/)
- [3P] NVIDIA ended Game Ready drivers for Maxwell, Pascal and Volta in October 2025; quarterly critical security updates continue until October 2028. GTX 900M notebooks are covered. Latest security driver: 582.78 (30 September 2026) — [VideoCardz](https://videocardz.com/newz/nvidia-releases-geforce-582-78-security-driver-for-gtx-700-900-and-10-series-gpus); [Windows Central](https://www.windowscentral.com/hardware/nvidia/nvidia-end-of-life-pascal-maxwell-volta-windows-10); [OC3D](https://overclock3d.net/news/gpu-displays/nvidia-confirms-end-of-life-plans-for-its-maxwell-pascal-and-volta-gpus/)

### Inferences
- The user said "older Intel Core i7"; the i7-6700HQ is the only i7 PSREF lists for the Intel Y700-15. The exact sub-model (80NV/80NW, 15 vs 17 inch, 2 GB vs 4 GB VRAM, FHD vs UHD panel) is unknown and should be read off the machine.
- If HDMI is Intel-wired (likely), every frame the GTX 960M renders for the projector is copied through the Intel HD 530 (Optimus). That adds overhead and is a known cause of frame drops in VJ software (Resolume publishes an "NVIDIA Optimus workaround" article, see Q9).
- As of November 2026 a Windows 10 Y700 receives no OS security patches unless enrolled in paid/commercial ESU [BK for the commercial tier]. An offline, show-only machine can tolerate this; a networked one is a risk.
- A ten-year-old battery will not deliver the 1.5 hours under load measured when new; treat the Y700 as mains-only.

### Gaps
- No Lenovo schematic or manual confirming the HDMI wiring was found.
- NVIDIA's own support article listing 900M models was not retrieved; coverage rests on tech press.

---

## Q9. What can the Y700 realistically run for mapping?

### Takeaway
It meets the published minimums of MadMapper 6 and HeavyM (OpenGL 3.3, Windows 10, 2 GB VRAM-class GPU) and is far below their recommended tiers (GTX 1060 / GTX 1080-class). It has hardware H.264 decode but no fixed-function HEVC decode on the NVIDIA GPU. A handful of 1080p HAP layers on a single 1080p output is plausible but unmeasured.

### Cited Findings
- [DOC] MadMapper 6: Windows 10 64-bit minimum; GPU must support OpenGL 3.3; 2 GB RAM; recommended 2–4 core CPU, 8 GB RAM, SSD, dedicated GPU; "optimal" example is a 6–8 core CPU with an Nvidia 1080 to 20xx-series card; Studio drivers preferred; VMs unsupported — [MadMapper requirements](https://docs.madmapper.com/madmapper/6/13.-setup-and-installation/requirements); [MadMapper FAQ](https://docs.madmapper.com/madmapper/6/faqs)
- [DOC] HeavyM: OpenGL 3.3; minimum an integrated Intel chip or a 2 GB-VRAM Nvidia/AMD card, Core i5 2.3 GHz 4 cores, 4 GB RAM; recommended GTX 1060 / RX 580 / Apple M1 and 8 GB RAM; supports Windows 8, 10, 11 — [HeavyM system requirements](https://help.heavym.net/hc/en-us/articles/360021446959-System-requirements)
- [3P, low quality] Resolume Arena 7: the launch-era reseller sheet gives Windows 7 SP1+, 256 MB VRAM, 4 GB RAM minimum and an RTX 2070 recommended; newer reseller pages quote a GTX 1050 2 GB minimum. The official Tech Specs page was not retrieved — [prolighting.de](https://www.prolighting.de/en/lighting-effects/lightcontroller/dmx-software/dmt-resolume-arena-7-0.html); [LicensedSoft](https://licensedsoft.com/product/resolume-arena-7-20-1/)
- [DOC] Resolume's support index includes an article titled "NVIDIA Optimus workaround": "Does Resolume drop FPS a lot when you send output to an external display from your laptop?" — [Resolume support](https://resolume.com/support/en/requirements)
- [3P] Video decode on GM107: H.264, MPEG-2/4 and MJPEG in hardware; no fixed-function HEVC or VP9 decode (only a hybrid GPU+CPU path), no HEVC encode; NVENC H.264 present — [NVIDIA forum](https://www.nvidia.com/en-us/geforce/forums/geforce-graphics-cards/5/290556/gtx-960m-hevc-encode-and-decode/?topicPage=22); [ffmpeg NVENC gist](https://gist.github.com/jbboehr/f487b659cac086b176703c718d797f3b); [Wikipedia: GeForce 900 series](https://en.wikipedia.org/wiki/GeForce_900_series)
- [ANEC] 4K 10-bit HEVC playback on a 960M was reported choppy — [Linus Tech Tips](https://linustechtips.com/topic/775245-choppy-10-bit-4k-hevc-playback-using-960m/)
- [3P] WebGPU's reference floor on Windows is D3D12 at feature level 11_1, or 11_0 with resource binding tier 2. Chrome 146 (March 2026) added a WebGPU compatibility mode over D3D11/GLES 3.1, on Android first, with Windows still exploratory — [gpuweb wiki](https://github.com/gpuweb/gpuweb/wiki/System-Requirements); [Cinevva](https://app.cinevva.com/news/2026-03-10-chrome-146-webgpu-compatibility)
- [3P] As of about December 2025 Google had given no firm end date for Chrome on Windows 10 — [How-To Geek](https://www.howtogeek.com/chrome-will-keep-working-on-windows-10-but-not-forever/)

### Inferences
- GTX 960M supports all BC formats natively [BK], so HAP works without transcoding. With 640 shaders and 2–4 GB VRAM, 4–6 layers of 1080p HAP at 60 fps is a reasonable expectation and 4K HAP layers are not. No benchmark was found; this is an estimate.
- HEVC media would decode on the Intel HD 530 (Skylake Quick Sync supports 8-bit HEVC [BK]) or on the CPU. H.264 and HAP are the safe codecs for this machine.
- WebGL2 will work in Chrome on this GPU [BK]. WebGPU may work if the driver reports binding tier 2 (check `chrome://gpu`), but a GPU on security-only drivers is a candidate for browser blocklists. Unverified.
- The Y700 can host MadMapper, HeavyM or Resolume today for a modest single-output show. It is a legacy platform: no OS patches, frozen GPU driver features, and each new version of those apps may raise its floor.

### Gaps
- No measured HAP layer counts on a GTX 960M.
- Resolume's official current minimum requirements.
- Whether current Chrome enables WebGPU on a GTX 960M under Windows 10 in November 2026.

---

## Q10. For one 1080p projector with 4–8 video layers plus warping, which device is the stronger and more reliable host?

### Takeaway
The iPad Air 5 is the stronger host on peak GPU, video decode efficiency, silence, portability, battery and platform lifetime. The Y700 wins on openness: it runs existing pro software today, has native BC/HAP, wired Ethernet and several USB ports, and has no foreground or background restrictions. For a new standalone app, the iPad is the better target; the Y700 is the fallback for running MadMapper-class software now.

### Cited Findings
- [3P] Technical.city combined index: M1 8-core GPU 12.03 vs GTX 960M 7.64 (M1 +57.5%). 3DMark Ice Storm GPU: 280,200 vs 226,308 (M1 +23.8%). Its game samples favour the M1 at 900p, 1440p and 4K, and the 960M by 25% at 1080p — [Technical.city](https://technical.city/en/video/Apple-M1-8-Core-GPU-vs-GeForce-GTX-960M)
- [3P] GTX 960M averages: Fire Strike Graphics 4,294; Time Spy Graphics 1,148; Ice Storm Unlimited Graphics about 224,199 — [Notebookcheck GTX 960M](https://www.notebookcheck.net/NVIDIA-GeForce-GTX-960M.138006.0.html)
- [3P] M1 8-core GPU: Wild Life Extreme about 4,966; Steel Nomad Lite 1,979; Solar Bay 6,317 — [Nanoreview M1 GPU](https://nanoreview.net/en/gpu/apple-m1-gpu-8-core)
- [3P] The iPad Air 5 holds about 67–72% of peak GPU performance after 20 minutes of maximum load, with no fan — [Notebookcheck](https://www.notebookcheck.net/Apple-iPad-Air-5-2022-Review-Many-Yays-Few-Nays.610447.0.html); [UL Benchmarks](https://benchmarks.ul.com/hardware/tablet/Apple+iPad+Air+(2022)+review)
- [3P] Y700 under load: 41.4–47.0 dB(A), 1.5 hours on battery when new, 2.6 kg — [Notebookcheck Face Off](https://www.notebookcheck.net/Face-Off-Lenovo-Ideapad-Y700-15ISK-vs-Gigabyte-P55W-v5-vs-Dell-XPS-15-9550.160950.0.html); [PSREF](https://psref.lenovo.com/syspool/Sys/PDF/Lenovo_Laptops/ideapad_Y700_15/ideapad_Y700_15_Spec.PDF)
- [DOC] iPad Air 5: 461 g, 28.6 Wh, up to 10 hours light use — [Apple Support 111887](https://support.apple.com/en-us/111887)

### Inferences
| Criterion | iPad Air 5 (M1, 8 GB, 64 GB) | Lenovo Y700 (i7-6700HQ, GTX 960M) |
|---|---|---|
| Peak GPU | About 25–60% faster in the cross-platform figures found | Slower; 2015 mid-range mobile GPU |
| Sustained GPU | About 67–72% of peak when saturated; even throttled it is roughly level with the 960M's peak | Fan-cooled, holds performance; old thermal paste and dust are a risk [BK] |
| H.264 / HEVC decode | Hardware for both | H.264 on NVIDIA; HEVC only hybrid or via Intel iGPU |
| HAP | Needs BC runtime check; fallback required | Native |
| Outputs | 1 (USB-C → HDMI 2.0) | 1 HDMI 1.4 (+ internal screen), probably via Intel iGPU |
| Ports | 1 USB-C (hub needed) | 3 USB-A, Ethernet, HDMI, audio |
| Background / lock limits | Severe (foreground only) | None |
| Noise | Silent | 41–47 dB(A) under load |
| Weight / battery | 461 g; hours on battery | 2.6 kg; mains only in practice |
| OS / driver support | Current iPadOS 27 | Windows 10 out of support; no Windows 11; security-only GPU drivers to Oct 2028 |
| Storage | 64 GB internal | Upgradable SSD/HDD [BK] |
| Existing pro software | None at MadMapper level | MadMapper, Resolume, HeavyM run (minimum tier) |

- The benchmark comparison is imperfect: no test was found that ran the same modern benchmark on both GPUs. The direction (M1 ahead) is consistent across the sources found; the margin is uncertain.
- Reliability for an unattended show favours the iPad on hardware (no moving parts, current OS) and the Y700 on software freedom (nothing can background the app). The iPad risks are operator-side: an app switch, a lock, a hub disconnect, or heat.

### Gaps
- No like-for-like benchmark (same test, same API class) for M1 vs GTX 960M.
- The physical condition of the user's Y700 (battery, thermals, SSD vs HDD, RAM) is unknown.

---

## Q11. Hard platform constraints the app design must respect, and a realistic performance budget

### Takeaway
Design for: one external display at 1080p60 over wired HDMI, foreground-only operation with the iPad as the sole control surface, H.264/HEVC as guaranteed codecs with HAP gated on a runtime check, a resident memory footprint under about 3 GB, and a steady-state GPU load under about 60% of peak. Everything below is derived from the cited findings in Q1–Q10; items that still need a device test are flagged.

### Cited Findings
- One external display, up to 6K60 by spec; apps appear on HDMI at 1080p60 — [Apple Support 111887](https://support.apple.com/en-us/111887); [Apple Support 108894](https://support.apple.com/en-us/108894)
- Sustained GPU performance about 67–72% of peak when saturated; light loads stay about 98% stable — [Notebookcheck](https://www.notebookcheck.net/Apple-iPad-Air-5-2022-Review-Many-Yays-Few-Nays.610447.0.html); [UL Benchmarks](https://benchmarks.ul.com/hardware/tablet/Apple+iPad+Air+(2022)+review)
- M1 hardware decode covers H.264/HEVC only — [Softron](https://softron.zendesk.com/hc/en-us/articles/11209248309020-About-Apple-Silicon-Computers-Hardware-Accelerators)
- BC textures on M1 iPads are per-device, checked at runtime — [Apple Metal Feature Set Tables](https://developer.apple.com/metal/Metal-Feature-Set-Tables.pdf)
- Per-app memory reports on 8 GB iPads range from about 3.3 GB to about 6 GB — [9to5Mac](https://9to5mac.com/2021/05/28/ipad-pro-ram-limits/); [NX2Apple issue #755](https://github.com/LNPANDY/NX2Apple/issues/755); [UTM issue #3982](https://github.com/utmapp/UTM/issues/3982)
- Background GPU work is rejected by Metal; background UDP is unsupported — [react-native-skia issue #4290](https://github.com/wcandillon/react-native-skia/issues/4290); [Apple Developer Forums 822012](https://developer.apple.com/forums/thread/822012)
- Operating ambient range 0–35 °C; 28.6 Wh battery; 64 GB storage on this unit — [Apple Support 111887](https://support.apple.com/en-us/111887)

### Inferences
**Hard constraints (iPad Air 5, iPadOS 27)**
1. **One output.** Exactly one external display. No MST, no DisplayLink, no second projector natively. Multi-projector is out of scope for v1, or an explicitly experimental "splitter" mode.
2. **Non-interactive output scene.** All interaction happens on the iPad screen; the projector scene takes no input. On iPadOS 27 the app must register a scene accessory and use the UIScene lifecycle.
3. **Foreground only.** Output, networking and rendering stop if the app is backgrounded or the iPad locks. Show mode must disable the idle timer, and the operator guide must cover Auto-Lock Never, Guided Access, Do Not Disturb and disabling Low Power Mode.
4. **Output mode is given, not chosen freely.** Target 1920x1080 at 60 Hz. Read the actual mode at connect time, render to it exactly, and show it to the user. No custom resolutions; ultrawide and sub-1080p displays are unreliable.
5. **Wired is the pro path.** USB-C → HDMI through a powered hub with PD passthrough. AirPlay is a labelled convenience mode (about 80–200 ms latency).
6. **One USB-C port, 10 Gb/s, no Thunderbolt.** Video, power, MIDI, audio, Ethernet and storage share it through a hub.
7. **Codecs.** H.264 and HEVC are hardware-decoded. ProRes is CPU-decoded on M1; AV1 has no hardware path. HAP requires `supportsBCTextureCompression == true`, otherwise transcode on import.
8. **Memory.** Jetsam kills without warning. Budget under about 3 GB resident; request the increased-memory-limit entitlement; keep decoded-frame queues short.
9. **Storage.** 64 GB internal. Offer compact show codecs and in-place playback from external storage, with a preflight that media is reachable.
10. **Thermal.** Passive cooling; rated to 35 °C ambient. Monitor thermal state and degrade gracefully. Expect worse behaviour while charging in a warm venue.
11. **Networking.** Local Network permission prompt; multicast/broadcast (sACN, Art-Net broadcast) needs Apple's restricted entitlement; unicast OSC/Art-Net needs only the prompt. All foreground only.
12. **No LiDAR.** Camera calibration is RGB-only. Camera use requires the app to be the only foreground app unless the multitasking-camera entitlement applies.
13. **No Syphon/Spout, no genlock, no touch on output.** NDI is the only inter-app video link, licence pending confirmation.
14. [BK] **Development and distribution.** A native iPad app must be built and signed with Xcode on macOS and distributed through TestFlight/App Store or a paid developer account; neither of the user's two devices can build it. This was not researched here and should be confirmed by whoever covers tooling. A browser-based (WebGPU) app cannot create the dedicated external-display scene [BK]; it could only be shown through mirroring or as a window on an extended desktop.

**Realistic performance budget (single 1080p60 output, design target, to be validated on the device)**
| Resource | Budget | Confidence |
|---|---|---|
| Output | 1920x1080 at 60 fps, 16.6 ms per frame | High (documented HDMI behaviour) |
| GPU load, steady state | ≤ about 60% of peak, so the sustained throttle floor (about 67%) is never reached | Medium (from 3DMark stress data) |
| Video layers, hardware H.264/HEVC | Guaranteed tier: 4 x 1080p at 30–60 fps. Stretch tier: 6–8 x 1080p (30 fps sources preferred) | Low to medium (extrapolated from LumaFusion multi-4K reports; no M1 session-count data) |
| 4K sources | 1–2 at most; downscale on import to the size actually projected | Low |
| HAP layers (if BC is available) | 4–6 x 1080p; M1 hardware handled 6 x 4K60 HAP on macOS | Medium for GPU, unknown for iPad storage I/O |
| Image and shader layers | Many (8+ generative layers are shipping in VS on iPad) | Medium |
| Warp and masks | Corner-pin and mesh warp per layer plus masks are negligible GPU cost at 1080p compared with decode | High [BK reasoning] |
| iPad preview UI | Keep the on-device preview at reduced resolution (the internal panel has 1.9x the pixels of the output) | Medium |
| Memory | ≤ about 3 GB resident; about 8.3 MB per decoded 1080p BGRA frame | Medium |
| Runtime | Unlimited on PD power at room temperature; on battery, unmeasured and far below Apple's 10 h light-use figure | Low |

**Device tests that settle the open points (each takes minutes on the real iPad)**
- Print `MTLCreateSystemDefaultDevice().supportsBCTextureCompression`.
- Connect the actual projector and log `UIScreen.availableModes`, `preferredMode`, bounds and scale for the external scene; display a 1-pixel border pattern.
- Play N simultaneous 1080p HEVC streams through AVPlayerItemVideoOutput into Metal for 30 minutes while logging frame time and `ProcessInfo.thermalState`, on battery and on PD power.
- Lock the iPad and switch apps during output to document exactly what the projector shows.

### Gaps
- All "stretch tier" numbers are estimates until the device tests above are run.
- The October note's claim about the iPadOS 27 scene-accessory API was not re-verified against Apple's page (it would not render).
- Tooling constraints (Mac requirement, developer account, entitlement approvals timing) were outside this assignment and are flagged only as background knowledge.
