# Cross-platform architecture for a professional real-time projection-mapping + LED/DMX-mapping app (Windows, macOS, iPadOS, iOS, Android) — state as of October 2026

Research notes. Date of research: 2026-10-24. Every factual line has an inline source. Lines tagged **[BK]** are from the researcher's background knowledge and were NOT re-verified this session (the shared web-search budget ran out partway through). They sit in "Inferences" and should be spot-checked before they go into the final report. Older sources are labelled with their year.

---

## Q1. Stack options for real-time GPU rendering + video + low-latency networking on all 5 platforms; what shipping pro AV apps use; licensing costs

### Takeaway
No single off-the-shelf stack covers all five platforms with pro video (HAP/NotchLC/ProRes), multi-output and raw UDP. Shipping pro tools use custom C++ engines: TouchDesigner is C++ on Vulkan, with MoltenVK on macOS; MadMapper is OpenGL; disguise, Pixera and Watchout use proprietary engines. Game engines (Unity, Unreal) appear mostly as content plug-ins, not as the mapping host. The two realistic foundations are (a) a Rust core with wgpu plus per-platform native video and networking glue, or (b) C++ with Qt 6 RHI (or bgfx/Diligent). Either way, the UI layer sits on top as a replaceable piece.

### Cited Findings

**Rust + wgpu**
- wgpu's latest release is v30.0.1 (2026-08-22). v30.0.0 shipped 2026-07-01, v29.0.0 on 2026-03-19 and v28.0.0 on 2025-12-18. The project ships a breaking major roughly every three months. v30 broke vertex-buffer layouts (`&[Option<VertexBufferLayout>]`) and changed naga's integer interpolation defaults — [docs.rs wgpu](https://docs.rs/crate/wgpu/latest); [wgpu releases](https://github.com/gfx-rs/wgpu/releases)
- wgpu-native's latest release is v29.0.1.1 (2026-06-23). It is the C-ABI build for non-Rust hosts — [wgpu-native releases](https://github.com/gfx-rs/wgpu-native/releases)
- There is a historical wgpu bug where an M1 Mac reported the wrong set of compressed texture formats. Code should check format support at runtime and not assume it — [wgpu issue #2452](https://github.com/gfx-rs/wgpu/issues/2452)
- Slint has three licences: a royalty-free licence for proprietary apps that covers Desktop and Mobile but not embedded, GPLv3, and paid commercial tiers. Startup/Individual is for ≤10 employees and ≤€2M turnover. Embedded royalties start at $1/device — [Slint pricing](https://slint.dev/pricing)
- The Tauri v2 updater requires signed updates: "Tauri's updater needs a signature to verify that the update is from a trusted source. This cannot be disabled." Keys come from `tauri signer generate` — [Tauri updater plugin](https://v2.tauri.app/plugin/updater/)
- Mizer is an open-source node-based lighting controller built with a Rust core and a Flutter UI (needs cbindgen and protoc). It supports Art-Net, sACN, DMX and MIDI and is licensed AGPL-3.0. It is a working example of the "Rust engine + Flutter UI" split in this domain — [mizer GitHub](https://github.com/maxjoehnk/mizer)

**C++ (Vulkan/MoltenVK, Qt RHI, bgfx/Diligent)**
- TouchDesigner moved entirely to Vulkan in its 2022 builds and dropped OpenGL. On macOS it runs through MoltenVK on top of Metal. Geometry shaders are gone on macOS. Compute shaders now work everywhere, which made NotchLC encode/decode on macOS possible, and GLSL 4.60 is available on macOS — [Derivative: Vulkan](https://derivative.ca/UserGuide/Vulkan); [2022 Official Update](https://derivative.ca/community-post/2022-official-update/66222)
- MoltenVK costs show up in practice. TouchDesigner 2025 experimental builds list "Mac GPU architecture limitations and some bugs with respect to Vulkan-Metal (MoltenVK)", and Intel Macs with AMD GPUs crashed at start in 2025.30060 (Jun 2025). In 2025.30960 (Sep 2025), POPs were still not working on those Macs. The current official build is 2025.33230 (2026-09-01) — [Experimental 2025.30060](https://derivative.ca/release/experimental-202530060/72143); [Experimental 2025.30960](https://derivative.ca/release/experimental-202530960/72780); [Release Notes](https://derivative.ca/UserGuide/Release_Notes)
- Qt 6 QRhi supports OpenGL 2.1/ES 2.0+, D3D11 (11.2+), D3D12 (Win10 1703+), Metal 1.2+, Vulkan 1.0+ and a Null backend. It has been available since Qt 6.6, but only through `Qt::GuiPrivate` (`#include <rhi/qrhi.h>`). Qt says "There are no source or binary compatibility guarantees for these classes": the API is only guaranteed to work with the Qt version you built against — [Qt docs: QRhi](https://doc.qt.io/qt-6/qrhi.html)
- Qt licensing has three paths. LGPL is free for commercial use if you meet its obligations. Qt for Small Business costs €546/yr per developer for Application Development (≤€1M revenue/funding, max 3 licences, 5 support tickets/yr) or €1,090/yr for Device Creation. Standard licences cost far more: a reseller quotes €4,200–4,800/yr — [Qt for Small Business](https://www.qt.io/development/qt-for-small-business); [Somco Qt license guide](https://somcosoftware.com/en/qt-license)
- ossia score is an open-source interactive-show sequencer for OSC, MIDI, DMX, sound and video, with Spout/Syphon/NDI/shmdata video I/O, GPU 3D geometry and ISF shaders. It ships for Windows, macOS and Linux, plus WebAssembly, down to Raspberry Pi Zero 2. Its README tags Qt but does not mention RHI — [ossia/score GitHub](https://github.com/ossia/score)
- Splash (SAT Montréal Metalab) is GPLv3 multi-projector mapping software for Linux and macOS. It does calibration of projector intrinsics/extrinsics, blending and colour, takes HAP, NDI and shmdata input, and has a Blender add-on. It has been tested with 8 outputs on 2 GPUs, but only on a single computer; multi-computer support is "planned" — [Splash docs](https://sat-mtl.gitlab.io/documentation/splash/en/); [projection-mapping.org: Splash](https://projection-mapping.org/splash/)

**Game engines**
- Unity: from 2026-01-12, Unity Pro costs $2,310/seat/yr (up from $2,200), or $210/month. Pro is required at ≥$200k annual revenue + funding, and contractors are counted against their clients' revenue. Non-game apps above $1M need a custom-priced "Industry" licence, and Personal cannot be used for them. All of these figures come from third-party summaries — [Tech Insider 2026](https://tech-insider.org/unity-vs-unreal-engine-2026/); [checkthat.ai Unity pricing](https://checkthat.ai/brands/unity/pricing); [Slide Factory cost analysis](https://www.theslidefactory.com/post/unity-vs-unreal-cost-analysis)
- KlakHap, the main free HAP player for Unity, supports only "64-bit desktop platforms (Windows, macOS, and Linux)". It plays HAP, HAP Alpha and HAP Q but not HAP Q Alpha, in .mov only, on Unity 2022.3+. It adds one frame of latency on macOS/Linux unless `HAP_NO_DELAY` is set — [KlakHap GitHub](https://github.com/keijiro/KlakHap)
- Unreal: the Standard licence charges 5% on gross revenue above $1M per product. This explicitly covers "any game or other application that relies on Unreal Engine code at runtime and is licensed to third-party end users", so a mapping app sold to customers is on the royalty track. The seat subscription ($1,850/seat/yr) applies to companies with >$1M revenue that do *not* distribute UE-based apps (archviz, film, etc.). Secondary sources disagree on whether the seat licence is optional — [Epic pricing update blog (2024)](https://www.unrealengine.com/blog/we-are-updating-unreal-engine-twinmotion-and-realitycapture-pricing-in-late-april); [PocketLantern 2026](https://pocketlantern.dev/briefs/unreal-engine-5-4-seat-subscription-vs-royalty-license-2026); [300mind 2026](https://300mind.studio/blog/unreal-engine-licensing-royalties/)
- UE 5.8 is the current stable release (2026-06-17), and UE 6 has been announced — [Wikipedia: Unreal Engine 5](https://en.wikipedia.org/wiki/Unreal_Engine_5)
- Godot 4.7 core supports only Ogg Theora video, decoded on the CPU with no hardware decode. H.264/H.265 are excluded from core because of patents, WebM was removed in 4.0, and audio is stereo-only. Other codecs have to come from extensions — [Godot docs: Playing videos](https://docs.godotengine.org/en/stable/tutorials/animation/playing_videos.html)

**Flutter / cross-platform UI toolkits**
- As of October 2026, Flutter GPU cannot sample external platform textures (MTLTexture, IOSurface, VkImage, AHardwareBuffer) without a copy. An open proposal (#194142) would add `gpuContext.importTexture(...)`, read-only. Rendering into externally owned targets exists only as a custom-engine prototype aimed at OpenXR (#192059) — [flutter#194142](https://github.com/flutter/flutter/issues/194142); [flutter#192059](https://github.com/flutter/flutter/issues/192059)
- flutter_scene is a 3D engine on Flutter GPU. It needs Flutter GPU enabled on every native platform and uses a WebGL2 backend on the web — [flutter_scene](https://github.com/bdero/flutter_scene)

**Web (WebGPU/PWA)**
- WebGPU shipped in Chrome 113 (Apr 2023: Windows D3D12, macOS, ChromeOS) and on Android in Chrome 121. Safari 26 (macOS Tahoe 26, iOS/iPadOS 26) has it on by default. Firefox enabled it in 141 on Windows and in 145 on macOS (Apple Silicon + Tahoe only). Firefox Android is targeted for late 2026 and unconfirmed — [Wikipedia: WebGPU](https://en.wikipedia.org/wiki/WebGPU); [abratabia WebGPU support (Jun 2026)](https://www.abratabia.com/webgpu/browser-support.php)

**What shipping pro AV apps use**
- MadMapper renders on OpenGL 3.3+ and does all processing "on the GPU attached to the main display". It decodes video with FFmpeg or the hardware decoder, has native HAP, and outputs up to 8K per projector. Its FAQ says moving Windows to Direct3D would improve multi-GPU support, with no date given — [MadMapper FAQ](https://madmapper.com/madmapper/faq); [MadMapper features](https://madmapper.com/madmapper/features)
- NotchLC is supported in TouchDesigner, disguise, Ventuz, Picturall (Analog Way) and AVPro Video for Unity (Windows Ultra Edition) — [NotchLC site](https://notchlc.notch.one/); [RenderHeads AVPro NotchLC page](https://www.renderheads.com/content/docs/AVProVideo/articles/feature-notchlc-codec.html)
- iPad DMX consoles (Luminair, Photon, Blackout) are native iOS apps that send Art-Net/sACN over Wi-Fi, or over Ethernet through third-party adapters — [Luminair](https://luminair.app/); [Photon](https://photon-ios.com/); [Blackout (App Store)](https://apps.apple.com/us/app/blackout-lighting-console/id1414562959)

### Inferences
- **Stack comparison** (synthesis of the findings above plus [BK]):

| Stack | GPU (Win/mac/iOS/Android) | Pro video path | Raw UDP / multicast | Mobile UI | Licence cost | Fit |
|---|---|---|---|---|---|---|
| Rust + wgpu (+egui/Slint/Flutter/Tauri UI) | DX12/Vulkan/Metal/Vulkan-or-GLES; one codebase | DIY: HAP is easy (BC upload + Snappy); VideoToolbox/MediaCodec/MF through FFI | Full control (std/tokio sockets) | egui is usable; Slint is royalty-free on mobile; Flutter is proven (Mizer) | MIT/Apache, $0 | **Strong** for core + render node. Expect quarterly wgpu breaking changes |
| C++ + Qt 6 (QML + QRhi) | D3D11/12, Metal, Vulkan, GL | DIY or QtMultimedia (FFmpeg backend) [BK] | Full | QML is mature on iOS/Android | LGPL free, or €546/dev/yr (small business) | **Strong**. QRhi is semi-private with no compat guarantees |
| C++ + bgfx/Diligent/raw Vulkan+MoltenVK | All | DIY | Full | Bring your own UI | Permissive [BK] | The TouchDesigner route: maximum control, maximum effort; MoltenVK caveats |
| Unity | All | AVPro (paid) or KlakHap (desktop only) | C# sockets fine | OK | $2,310/seat/yr above $200k; Industry licence for non-game >$1M | Weak as a host: licence risk, no mobile HAP in the free path |
| Unreal | Desktop strong; mobile heavy | Media Framework; poor pro-codec story [BK] | OK | Heavy | 5% of revenue above $1M (app distributed to end users) | Content plug-in only (e.g., disguise RenderStream model) |
| Godot 4 | All | Theora only in core | GDExtension | OK | MIT, $0 [BK] | Needs a custom video GDExtension; weak |
| Flutter (UI) + native renderer | n/a | Native texture via Texture widget [BK]; Flutter GPU can't import without a copy | Native side | Excellent | BSD, $0 [BK] | **Good controller/editor UI** over a Rust/C++ engine |
| Compose Multiplatform / React Native Skia | n/a | Native interop | Native side | Good | $0 [BK] | Controller UI only; not verified this session |
| Web (WebGPU PWA / Tauri / Electron) | WebGPU everywhere except some Firefox targets | WebCodecs; no HAP/NotchLC [BK] | **Browsers cannot send raw UDP** (Art-Net/sACN) [BK] | Good | $0 | Remote/control UI only; Tauri/Electron need a native sidecar for UDP |

- Recommended core: a Rust (or C++) engine process that owns the show model, timeline, renderer, video decode and protocol I/O, with a thin, swappable UI process. This mirrors TouchDesigner's and MadMapper's "own the engine" approach and keeps Unity/Unreal licence exposure (5% royalty / per-seat) off the table.
- wgpu's three-month breaking cadence means pinning versions and budgeting upgrade work each quarter. Qt's QRhi carries the same kind of risk ("no compatibility guarantees").
- [BK] Compose Multiplatform for iOS was declared stable in 1.8.0 (May 2025). The JetBrains blog returned HTTP 403 this session, so this is unverified.

### Gaps
- Could not verify the internal stacks of Resolume, Millumin, HeavyM, Smode, Pixera or disguise d3 (all proprietary; no public engineering posts found within the search budget).
- Unity Industry licence pricing is custom-quoted, and official Unity/Unreal pages returned 403. Licence figures come from secondary sources.
- React Native Skia/WebGPU and the Kotlin/Compose Multiplatform status in 2026 were not verified (search budget exhausted).

---

## Q2. Video decoding: hardware decode per platform, pro codecs (HAP family, NotchLC, ProRes, DXV, H.264/HEVC/AV1), frame-accurate multi-clip playback, texture upload, 8K, mobile limits

### Takeaway
GPU-texture codecs (HAP family, NotchLC) are the pro standard because frames go to the GPU still compressed and are decoded there. HAP is open and trivial to implement on any API that supports BC (DXT) textures: all desktop GPUs, Apple9+ (A17 Pro/M3-class) iOS devices, and only some M1/M2 iPads. Most Android GPUs lack BC, so mobile needs a transcode-to-ASTC or CPU fallback. Hardware decoders (VideoToolbox, MediaCodec, Media Foundation/D3D11VA) handle H.264/HEVC/AV1/ProRes but are poor at many concurrent streams and frame-exact scrubbing.

### Cited Findings
- **HAP family (open spec)**. The spec defines seven variants. Hap1 is RGB DXT1/BC1. Hap5 (Alpha) is RGBA DXT5/BC3. HapY (Hap Q) is scaled YCoCg in DXT5/BC3. HapM (Hap Q Alpha) is YCoCg BC3 plus BC4 alpha. HapA (Alpha-only) is BC4. Hap7 (**HAP R**) is RGBA BPTC/BC7. HapH (HAP HDR) is BC6U/BC6S. The second-stage compressor is none or Snappy. Frames can be split into chunks "passed to their second-stage decompressor independently", which allows parallel decode. The spec "makes no recommendation on container format" — [HAP spec draft](https://github.com/Vidvox/hap/blob/master/documentation/HapVideoDRAFT.md)
- HAP R was announced in 2025. It has file sizes similar to HAP Q with higher quality via BC7, always includes alpha, is slower to encode, and is recommended "instead of HAP Q and HAP Q Alpha whenever possible" — [Vidvox HAP R benchmarks (Aug 7 2025)](https://vdmx.vidvox.net/blog/hap-r-benchmarks); [hap.video](https://hap.video/using-hap.html)
- FFmpeg master did not support HAP R/BC7 as of a June 2025 issue. A fork from Demolition Studios adds it. The archived Vidvox hap-qt-codec (QuickTime) was last updated Oct 2022, and HAP R lives in hap-in-avfoundation — [Vidvox/hap issue #47](https://github.com/Vidvox/hap/issues/47); [Vidvox GitHub](https://github.com/Vidvox); [VDMX6 announcement](https://vdmx.vidvox.net/blog/vdmx6)
- **BC textures on iOS/iPadOS**: Metal Feature Set Tables say "Some GPU devices in the Apple7 and Apple8 families support BC texture compression in iPadOS". Support is checked with `MTLDevice.supportsBCTextureCompression` (iOS 16.4+), and "from Apple9 onward" every GPU supports it — [Apple Metal Feature Set Tables](https://developer.apple.com/metal/Metal-Feature-Set-Tables.pdf)
- A real-world HAP-on-iOS failure was reported in October 2026: sokol_gfx enabled BC only on macOS, so HAP never played on iOS. The fix maps BC1–BC7 when `supportsBCTextureCompression` is true, and the iOS Simulator has no BC — [TrussC issue #645](https://github.com/TrussC-org/TrussC/issues/645); [TrussC PR #674](https://github.com/TrussC-org/TrussC/pull/674)
- Other projects confirm that only A17 Pro and newer, plus some M1/M2 iPads, sample BC. They fall back to CPU decode or ASTC transcode — [ARMSX2 PR #753](https://github.com/ARMSX2/ARMSX2/pull/753); [MuffinEMU PR #43](https://github.com/kiddreads/MuffinEMU/pull/43)
- **NotchLC** is a GPU codec: compressed frames are uploaded and decoded on the GPU. It gives "the equivalent of 10bit accuracy… (with 12bit of Luma data)" at 8:1–4:1 compression and is limited to DX11's maximum of 16384×16384. A "fully documented SDK [is] available under a commercial license", with DirectX, Metal and OpenGL implementations. Earlier announcements called it free and royalty-free for playback integration — [NotchLC site](https://notchlc.notch.one/); [Notch manual 2026.1: NotchLC](https://manual.notch.one/2026.1/en/docs/reference/notchlc/); [RedShark: NotchLC on macOS](https://www.redsharknews.com/production/item/7016-notchlc-gpu-powered-intermediary-and-playback-codec-now-supports-macos)
- AVPro Video notes that NotchLC uses GPU compute "not… the dedicated hardware video decoder" — [RenderHeads AVPro NotchLC](https://www.renderheads.com/content/docs/AVProVideo/articles/feature-notchlc-codec.html)
- **iPad Pro (M5)** media engine: hardware-accelerated H.264, HEVC, ProRes and ProRes RAW, a ProRes encode/decode engine and AV1 decode. It has 12 GB unified memory (16 GB on 1–2 TB models) and 153 GB/s bandwidth — [Apple iPad Pro specs](https://www.apple.com/ipad-pro/specs/)
- MadMapper: "FFMPEG or Hardware Decoder based with native HAP decoding", 8K per projector — [MadMapper features](https://madmapper.com/madmapper/features)
- Godot core is Theora-only, decoded on the CPU (see Q1) — [Godot docs](https://docs.godotengine.org/en/stable/tutorials/animation/playing_videos.html)

### Inferences
- [BK] Per-platform hardware decode APIs:
  - **Windows**: Media Foundation with the D3D11 video decoder (DXVA2/D3D11VA), or D3D12 Video. Output NV12/P010 textures can be sampled without a CPU round-trip.
  - **macOS/iOS**: VideoToolbox `VTDecompressionSession` → CVPixelBuffer (IOSurface-backed) → `CVMetalTextureCache` gives zero-copy Metal textures. AVFoundation `AVPlayerItemVideoOutput` is the simpler route.
  - **Android**: `MediaCodec` (or NDK `AMediaCodec`) → `ImageReader`/`AHardwareBuffer` → Vulkan import via `VK_ANDROID_external_memory_android_hardware_buffer`, or GLES via `EGLImage`.
  - wgpu exposes none of these directly. Interop needs `wgpu-hal` raw handles or a platform copy, and that interop layer is the largest custom-work item in a Rust stack.
- [BK] Hardware decoders have a limited number of concurrent sessions and cost GOP seek latency on scrub. Frame-accurate multi-clip playback with instant scrubbing is the reason the industry uses intra-only GPU codecs (HAP, NotchLC, DXV). Plan HAP/NotchLC as the "show" codecs and H.264/HEVC/AV1 as convenience import formats, or transcode on import.
- [BK] Most Android GPUs (Adreno, Mali, Immortalis) expose ASTC/ETC2 but not BC (`VkPhysicalDeviceFeatures.textureCompressionBC` is usually false). HAP on Android therefore needs either a CPU BC→RGBA decode (costly at 4K) or an offline transcode to an ASTC-based house format. The same fallback applies to iPads that report `supportsBCTextureCompression == false`.
- [BK] DXV (Resolume) is proprietary and tied to Resolume's Alley/Arena encoder. There is no public SDK.
- [BK] FFmpeg includes a reverse-engineered CPU NotchLC decoder (~2020), which is LGPL. A GPU-speed NotchLC path requires the commercial SDK.
- 8K canvases: NotchLC is capped at 16384²; [BK] Metal on Apple GPUs and D3D11/12 also cap 2D textures at 16384. An 8K×4K canvas fits, but a 16K-wide panorama has to be tiled. On iPad, 12–16 GB of shared memory limits how many 8K HAP R streams can be decoded at once. Benchmark before promising anything.

### Gaps
- No verified per-device numbers for concurrent hardware decode sessions (iPad M5, Snapdragon 8 Elite, NVIDIA NVDEC) were found within the search budget.
- Android BC support per GPU vendor in 2026 was not verified.
- The official NotchLC SDK pricing and licence text are not public ("contact sales").
- DXV licensing and the details of Apple's ProRes decoding licence for third-party apps on Windows were not researched.

---

## Q3. Multi-display output: multiple projectors from Windows/macOS, fullscreen exclusive, EDID, display identification, GPU limits, Mosaic/Eyefinity, genlock/framelock; iPad/iPhone/Android external displays; AirPlay/Chromecast

### Takeaway
On Windows, use DXGI flip-model borderless fullscreen windows per output. Microsoft says these match fullscreen exclusive through "Independent Flip". For large walls, use NVIDIA Mosaic (up to 16 outputs per system) with RTX PRO Sync for frame/genlock. On mobile: an iPad gives one external display (up to 6K60 on M5) through a non-interactive scene that, from iOS 27, must be explicitly registered. iPhone outputs up to 4K60 over USB-C DisplayPort. Android 16 QPR3 brought connected displays to GA on Pixel 8+ and recent Samsung devices.

### Cited Findings
- Microsoft: "Flip model presents go as far as making windowed mode effectively equivalent or better when compared to the classic 'fullscreen exclusive' mode." With DirectFlip/Independent Flip, frames go "directly to the screen… with the same efficiency as fullscreen exclusive". `DXGI_SWAP_CHAIN_FLAG_FRAME_LATENCY_WAITABLE_OBJECT` gets down to 1 frame of latency, and PresentMon shows which present mode is actually in use — [Microsoft Learn: use DXGI flip model (updated 2026-04)](https://learn.microsoft.com/en-us/windows/win32/direct3ddxgi/for-best-performance--use-dxgi-flip-model)
- NVIDIA Mosaic can "span any application across up to 16 high-resolution panels or projectors from a single system". It is available on RTX PRO, RTX and Quadro professional products, and Projector Overlap and Seamless Image need a Quadro M4000 or higher — [NVIDIA Mosaic](https://www.nvidia.com/en-us/design-visualization/solutions/nvidia-mosaic-technology/)
- Quadro Sync II connects to up to 4 professional GPUs for genlock and framelock. In multi-PC setups, each PC needs its own Sync card, daisy-chained by RJ45 — [Mechdyne whitepaper](https://www.mechdyne.com/av-vr-solutions/whitepaper/synchronizing-large-immersive-systems/)
- The NVIDIA driver 575 README renames the device "RTX PRO Sync". Its listed compatible GPUs (RTX A6000, A40, Quadro RTX 8000…P4000) are unchanged from the Quadro Sync II list. PNY sells "NVIDIA RTX PRO Sync" alongside the RTX PRO 6000 Blackwell. No source confirmed Blackwell compatibility or whether this is new hardware — [NVIDIA framelock README 575.51.02](https://download.nvidia.com/solaris/575.51.02/README/framelock.html); [PNY RTX PRO Sync](https://www.pny.com/professional/hardware/nvidia-pro-sync)
- Pixera's sync practice:
  - Servers use Quadro Sync II with Quadro RTX cards.
  - All synced displays need the same resolution, the same refresh rate and matching EDIDs.
  - Multi-server setups use one sync master and clients cabled directly to each other: "the Sync card must never be connected to a network switch".
  - Sync must be re-enabled after any display or resolution change, and the render engine restarted.
  - Keep the GUI monitor out of the sync group; an external house-sync input is available.
  — [Pixera help: Genlock/Framelock](https://help.pixera.one/1214969-synchronize-outputs-genlock-framelock-setup)
- MadMapper processes everything on the GPU attached to the main display, and multi-GPU is limited under OpenGL — [MadMapper FAQ](https://madmapper.com/madmapper/faq)
- **iPad**: iPad Pro (M5) "Supports one external display with up to 6K resolution at 60Hz or up to 5K resolution at 120Hz" over Thunderbolt/USB4 (40 Gb/s) — [Apple iPad Pro specs](https://www.apple.com/ipad-pro/specs/)
- Stage Manager extended display arrived in iPadOS 16.2 for M-series iPads, at up to 6K — [MacStories (2022)](https://www.macstories.net/stories/stage-manager-external-displays-finally/)
- **iPad app content on an external display**: the only third-party role is `UIWindowSceneSessionRoleExternalDisplayNonInteractive`. That scene receives no touch, pointer or keyboard input, so the iPad must act as the controller. The UIScreen connect/disconnect APIs were deprecated in iOS 16 — [GitHub: iPadA16_Screen_Extend](https://github.com/UtsavMandal2022/iPadA16_Screen_Extend); [Cindori: SwiftUI external display](https://cindori.com/developer/swiftui-external-display-ios); [Scaena PR #239](https://github.com/welshofer/Scaena/pull/239)
- **iOS/iPadOS 27 change**: per Apple's article "Presenting content on a connected display" (quoted in the PR), "Beginning in iOS 27, your app receives a scene with the windowExternalDisplayNonInteractive role only after it registers a scene accessory." The new API is `UIViewController.registerSceneAccessory(_:)` with `UISceneAccessory.externalNonInteractive(sceneConfiguration:)`. Apps built with the Xcode 27 SDK must adopt the UIScene lifecycle or they trap at launch — [moonlight-ios PR #4](https://github.com/jamaikak/moonlight-ios/pull/4); [ExternalDisplayDemo (iOS 27)](https://github.com/tangzzz-fan/ExternalDisplayDemo)
- Pitfalls:
  - Creating a window for the external scene ends mirroring, so do it only when intended.
  - Capacitor's template spawned a second app instance on the external display.
  - WebKit fullscreen crashes inside non-interactive external windows.
  — [Capacitor issue #8648](https://github.com/ionic-team/capacitor/issues/8648); [Apple forums 796897](https://developer.apple.com/forums/thread/796897)
- Older third-party report: an app's external-display output was capped at the iPad's own native resolution (e.g., 2360×1640 on an iPad Air M1) — [moonlight-ios issue #634](https://github.com/moonlight-stream/moonlight-ios/issues/634)
- **iPhone**: all iPhone 15 and later models support DisplayPort Alt Mode over USB-C, up to 4K60 HDR. A USB 3.1+ cable is required, since the bundled cable is USB 2; one user was stuck at 2560×1440 until switching to a Thunderbolt cable. The Lightning AV adapter era was capped at 1600×900 — [MacRumors (2023)](https://www.macrumors.com/2023/09/13/all-iphone-15-models-support-displayport/); [Apple Support: USB-C on iPhone](https://support.apple.com/en-bw/105099); [Apple Community thread](https://discussions.apple.com/thread/255174398)
- **Android**: connected displays reached general availability with Android 16 QPR3 (March 2026) on Pixel 8/9/10 and Samsung S26, Fold7, Flip7 and Tab S11. Phones start an independent desktop session on the external display, and "apps are specific to the display on which they are running". Tablets extend one desktop across both screens. Google's guidance: "Don't assume a constant Display object"; handle density changes and display unplug — [Android Developers Blog (Mar 2026)](https://android-developers.googleblog.com/2026/03/android-devices-extend-seamlessly-to.html); [Developer preview (Jun 2025)](https://android-developers.googleblog.com/2025/06/developer-preview-enhanced-android-desktop-experiences-connected-displays.html); [sanenotes issue #565](https://github.com/swiftsaneai/sanenotes/issues/565)

### Inferences
- [BK] Windows output plumbing:
  - Enumerate outputs with `IDXGIFactory6::EnumAdapterByGpuPreference` → `IDXGIOutput6::GetDesc1`.
  - Use `QueryDisplayConfig`/`DisplayConfigGetDeviceInfo` (`DISPLAYCONFIG_TARGET_DEVICE_NAME`) for the monitor's friendly name, EDID manufacturer/product IDs and connector instance.
  - Persist output assignment by EDID + connector path, not by enumeration index. The index changes when a projector is power-cycled.
- [BK] EDID: projectors that drop off hot-plug detect during a show reshuffle Windows desktops. Pro installs use EDID emulators/locks (hardware dongles, or NVIDIA workstation "EDID management" in RTX PRO drivers) so outputs never disappear. The app should still survive an output vanishing by keeping the swapchain alive and reattaching.
- [BK] macOS: `NSScreen`/`CGDirectDisplayID` with `CGDisplaySerialNumber`/vendor/model for identification. Use `CAMetalLayer` fullscreen windows per screen, and `CAMetalDisplayLink` (macOS 14+) for per-display vsync pacing. Genlock hardware is not available on Macs, so Mac render nodes cannot be framelocked to each other. This is a reason to make Windows + RTX PRO the "big show" render node.
- [BK] AMD Eyefinity is the AMD equivalent of display spanning. AMD FirePro S400 was its sync module (legacy, older).
- The iPad is limited to a single external output and its scene receives no input. That suits "iPad as a small-gig render node driving one projector while its own screen is the controller". It does not support multi-projector edge-blending from one iPad without a hardware splitter (e.g., a Datapath or Matrox multi-viewer). [BK]
- iOS 27's scene-accessory requirement is a must-handle breaking change for any 2026–27 build. Plan for it now.
- [BK] AirPlay and Chromecast are compressed, buffered streams: AirPlay mirroring is typically hundreds of ms and Chromecast more. They are unsuitable for mapping outputs or anything that must sync with lighting. NDI or wired output is required.

### Gaps
- No primary source found for Android `Presentation`/`DisplayManager` behaviour under Android 16 connected displays, or for maximum external resolution on Android phones.
- No primary latency measurements for AirPlay or Chromecast were found (search budget).
- RTX PRO Sync compatibility with Blackwell RTX PRO GPUs is unconfirmed.
- AMD's current sync and EDID tools were not researched.

---

## Q4. Network output on mobile: Local Network permission, multicast entitlement (sACN), UDP broadcast (Art-Net), background suspension, Android MulticastLock, battery/thermal, wired Ethernet

### Takeaway
On iOS/iPadOS, sACN multicast and Art-Net broadcast both need the restricted `com.apple.developer.networking.multicast` entitlement, requested by form, plus the Local Network privacy prompt. Apple DTS confirmed in 2026 that there is **no supported way to keep sending or receiving UDP while the app is backgrounded or the screen is locked**. A phone or tablet therefore cannot be a reliable unattended output node. Design for "foreground-only plus nodes hold last look", or keep output on a desktop node. Android needs `MulticastLock` and a typed foreground service.

### Cited Findings
- Apple (2020): custom multicast/broadcast "give your app complete access to the user's local network, such access requires the `com.apple.developer.networking.multicast` restricted entitlement". With it, apps use `NWConnectionGroup` (Network.framework). Simulators work without it, but physical devices require it. The request form is at developer.apple.com/contact/request/networking-multicast — [Apple: How to use multicast networking in your app (Jun 22 2020)](https://developer.apple.com/news/?id=0oi77447); [request form](https://developer.apple.com/contact/request/networking-multicast)
- Entitlement process (developer reports, 2020–2021):
  - Describe the specific protocol, addresses and ports in the request.
  - Approval took ~5 business days to ~2 weeks, with no status tracking.
  - Once approved, enable it under "Additional Capabilities" on the App ID and use manual signing.
  - Grants are per team, so enterprise and App Store teams each need their own.
  — [Medium: Multicast Networking Entitlement](https://medium.com/@wadehuang.developer/multicast-networking-entitlement-3101991eb760); [Apple forums 683526](https://developer.apple.com/forums/thread/683526); [Apple forums 656773](https://developer.apple.com/forums/thread/656773); [Apple forums 679089](https://developer.apple.com/forums/thread/679089)
- Local network privacy (TN3179) applies on iOS, iPadOS, visionOS and macOS (macOS since 15 Sequoia), but not tvOS. It does not use TCC, so `tccutil` cannot reset it. A July 2025 update notes iOS 18 bug FB14321888, where the in-memory and persistent permission state can get out of sync. A stable code-signing identity and executable UUID stop repeated prompts — [TN3179](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy); [Michael Tsai: Local Network Privacy on Sequoia](https://mjtsai.com/blog/2024/10/02/local-network-privacy-on-sequoia/); [Eclectic Light (2025)](https://eclecticlight.co/2025/03/10/manage-privacy-protection-for-network-devices-and-others/); [Apple forums 777657](https://developer.apple.com/forums/thread/777657)
- **Background execution (decisive)**: an Art-Net/sACN app developer reported in 2026 that UDP receive "stops reliably ~30 seconds after the screen locks". Apple DTS (Quinn) replied:
  - "There's no special affordance for UDP. So, your question is equivalent to 'How can my app run indefinitely in the background?'"
  - `UIRequiresPersistentWiFi` "only takes an effect when your app is in the foreground".
  - VoIP background mode is "not how VoIP apps work".
  - Network Extension providers "won't work".
  - Conclusion: "I don't see a good path forward for you."
  
  The silent-audio keep-alive hack works technically but risks App Store rejection — [Apple Developer Forums thread 822012](https://developer.apple.com/forums/thread/822012)
- App Review 2.5.4: "Multitasking apps may only use background services for their intended purposes: VoIP, audio playback, location, task completion, local notifications, etc." — [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- Luminair's FAQ says when the app isn't running, "most Art-Net and sACN E1.31 to DMX interfaces will continue to output the last DMX signal transmitted". It sends over Wi-Fi or Ethernet through third-party adapters, and battery is better when using one protocol instead of both — [Luminair support](https://support.luminair.app/hc/en-us/sections/360006721172-General); [Luminair](https://luminair.app/)
- Photon (an iPad DMX console) advertises a "Background mode" as a paid-plan feature. The mechanism isn't disclosed — [Photon](https://photon-ios.com/)
- Android 14+: every foreground service needs a declared type and the matching permission. `connectedDevice` covers external devices "over Bluetooth, NFC, IR, USB, or a network connection". `specialUse` needs a manifest `<property>` justification that Play reviews. All types must be declared in Play Console (App content), with an explanation of user impact if deferred — [Android: FGS types required](https://developer.android.com/about/versions/14/changes/fgs-types-required); [Android: FGS service types](https://developer.android.com/develop/background-work/services/fgs/service-types); [Play Console Help 13392821](https://support.google.com/googleplay/android-developer/answer/13392821?hl=en)
- Android ADPF Thermal API lets an app "monitor the thermal state of a device so that the application can proactively adjust workload before it becomes unsustainable". Power Efficiency Mode arrived in Android 15 — [Android ADPF](https://developer.android.com/games/optimize/adpf)
- iPad Pro (M5) has Wi-Fi 7 2×2 and a Thunderbolt/USB4 port. Ethernet is not listed on the spec page — [Apple iPad Pro specs](https://www.apple.com/ipad-pro/specs/)

### Inferences
- [BK] Android: `WifiManager.createMulticastLock(tag).acquire()` plus the `CHANGE_WIFI_MULTICAST_STATE` permission are needed to *receive* multicast (sACN in, mDNS) over Wi-Fi. Sending usually works without the lock. Release the lock when idle because it costs battery. The official page was fetched but its body was not readable this session.
- [BK] iOS/iPadOS support USB/Thunderbolt Ethernet adapters natively (CDC-ECM and common chipsets). Wired Ethernet is strongly preferred for sACN/Art-Net from mobile, because Wi-Fi multicast is rate-limited and lossy (APs send multicast at basic rates). Unicast sACN/Art-Net to known nodes is preferable over Wi-Fi.
- Art-Net broadcast (to 2.x/10.x or the subnet broadcast address) also needs the multicast entitlement on iOS, since it covers "multicast and broadcast". Art-Net unicast to discovered nodes only needs the Local Network permission. [Inference from the Apple wording above]
- Architecture implication: a mobile device can be (a) a controller/remote, which is fine because it only needs foreground time; (b) a calibration camera, also foreground; or (c) a small-gig output node. In case (c), the operator must keep the app foreground with `isIdleTimerDisabled = true` [BK], and nodes or the desktop must hold last look if the app is backgrounded. Never let mobile be the only source of DMX in a show that can't go dark.
- [BK] Thermal: iOS exposes `ProcessInfo.thermalState` (.nominal/.fair/.serious/.critical) and Android exposes `PowerManager.getThermalHeadroom()` (API 30+). Sustained 4K/6K output plus video decode on a fanless iPad or phone will throttle. Expose a "performance budget" UI and degrade by lowering canvas resolution or the number of layers.

### Gaps
- Current (2026) turnaround times for multicast entitlement approval come only from 2020–21 anecdotes; Apple publishes none.
- Whether App Review accepts audio background mode for DMX-output apps is unanswered (DTS declined to speak for App Review).
- The exact text of Android's MulticastLock docs and any Android 15/16 behaviour changes are unverified.

---

## Q5. Interop protocols: NDI, Spout, Syphon, OSC, MIDI, Ableton Link, Art-Net/sACN/DDP, LTC, Pro DJ Link

### Takeaway
Most protocols can be used in a closed-source product at no cost: Art-Net (royalty-free, OEM code plus credit line), sACN (ETC's Apache-2.0 library), Spout (BSD-2), Syphon, OSC, MIDI, and NDI on desktop (royalty-free SDK). Two have licence traps. **Ableton Link** is GPLv2+ unless you obtain Ableton's proprietary licence; iOS uses the separate LinkKit licence. **NDI's SDK terms changed in April 2026 (6.2.1)** with an exclusion list that appears to cover mobile and embedded platforms, so iOS/Android NDI needs confirmation from NDI. Pro DJ Link has no official SDK; it is reverse-engineered, and AlphaTheta offers PRO DJ LINK Bridge.

### Cited Findings
- **NDI**:
  - The SDK "remains royalty-free, subject to the SDK terms and conditions". The full exclusion list ships only with the SDK download (current version 6.3.2).
  - NDI 6.2.1 (2026-04-13) updated the SDK terms.
  - Advanced SDK trials on Android, iOS, tvOS and visionOS have a 5-minute runtime limit, versus 30 minutes on desktop. The licensing page then says these changes apply to the NDI SDK only, not Advanced, which contradicts the trial wording.
  - Requirements: link to ndi.video near every place NDI appears, use "NDI®" with the Vizrt NDI AB trademark statement, ship the NDI DLLs in the app folder, and don't redistribute NDI Tools.
  - H.264/H.265/AAC codec licensing is the developer's responsibility.
  
  — [NDI SDK Licensing](https://docs.ndi.video/all/developing-with-ndi/sdk/licensing); [NDI SDK Release Notes](https://docs.ndi.video/all/developing-with-ndi/sdk/release-notes)
- A version of the NDI SDK License Agreement lists exclusions such as "Windows IoT, Android, Linux, Linux derivatives, IOS or any similar operating system", which require "a commercial license agreement with NDI". The clause's exact scope was unclear from the snippet. Older guidance (~2024) allowed the free SDK on Android for store-sold mobile apps — [NDI SDK License Agreement PDF](https://downloads.ndi.tv/SDK/NDI_SDK/NDI%20SDK%20License%20Agreement.pdf); [NDI license (Nov 2024) PDF](https://downloads.ndi.tv/SDK/NDI_SDK/NDI%20License%20Agreement.pdf)
- **Spout** is "a video frame sharing system for Microsoft Windows" for sharing GPU textures like Syphon, under the BSD-2-Clause licence — [Spout2 GitHub](https://github.com/leadedge/Spout2)
- **Syphon** is an open-source macOS framework for real-time frame sharing between apps. It provides both SyphonMetalServer/Client and SyphonOpenGLServer/Client, and the README does not mention iOS — [Syphon-Framework GitHub](https://github.com/Syphon/Syphon-Framework)
- **Windows MIDI Services** reached GA on 2026-02-17 for Windows 11 24H2/25H2 through phased enablement. It has an in-box service and a MIDI 2.0 kernel driver, and every port is multi-client. The legacy WinMM and WinRT MIDI 1.0 APIs are repointed to the new service, so existing apps benefit without changes. It adds built-in loopback and high-resolution timing. The SDK Runtime and Tools are a separate out-of-band install — [Windows Experience Blog (Feb 17 2026)](https://blogs.windows.com/windowsexperience/2026/02/17/making-music-with-midi-just-got-a-real-boost-in-windows-11/); [heise (Feb 2026)](https://www.heise.de/en/news/Windows-MIDI-2-0-has-arrived-11181074.html)
- **Ableton Link**:
  - The cross-platform library is "dual licensed under GPLv2+ and a proprietary license"; contact link-devs@ableton.com for the proprietary licence.
  - iOS LinkKit is under the Link SDK License v2.0: royalty-free for iOS apps, but Link cannot be sold as an in-app purchase.
  - Custom LinkKit builds fall under the GPL, which Ableton notes is incompatible with the App Store.
  
  — [Ableton/link](https://github.com/Ableton/link); [LinkKit LICENSE](https://github.com/Ableton/LinkKit/blob/master/LICENSE.md); [Ableton/LinkKit](https://github.com/Ableton/LinkKit)
- **Art-Net** is available "for anyone to use on a royalty-free basis". Every product "requires an OEM Code from Artistic Licence", user guides must include the credit "Art-Net™ Designed by and Copyright Artistic Licence Engineering Ltd", and Art-Net is a trademark — [art-net.org.uk](https://art-net.org.uk/)
- **sACN**: ETC's official library is Apache-2.0 and implements ANSI E1.31-2018. It is C99 with a C++14 wrapper and includes Source, Receiver, Merge Receiver, DMX Merger and Source Detector. Its platform layer, EtcPal (Apache-2.0), supports Windows, macOS, Linux, FreeRTOS and lwIP; iOS and Android are not listed — [ETCLabs/sACN](https://github.com/ETCLabs/sACN); [sACN C++ API docs](https://etclabs.github.io/sACNDocs/2.0.2/group__sacn__cpp__api.html)
- **Pro DJ Link**:
  - AlphaTheta's free PRO DJ LINK Bridge app sends track and playback data from CDJs and DJMs to visual software. Since Sep 2026 it integrates SoundSwitch, on CDJ-3000X/3000/2000NXS2 and DJM-A9/V10/900NXS2.
  - On 2026-08-08 AlphaTheta disclosed a PRO DJ LINK vulnerability that lets someone with network access view data on connected PCs or USB/SD media. Details were withheld until a fix.
  - Open libraries are reverse-engineered: beat-link (Java), alphatheta-connect (TypeScript) and a Rust port. They bind UDP 50000–50002, which conflicts with rekordbox on the same host, and give CDJ-3000 absolute position at roughly 30 ms.
  
  — [rekordbox news (Sep 2026)](https://rekordbox.com/en/2026/09/rekordbox-for-mac-windows-and-pro-dj-link-bridge-support-soundswitch/); [Digital DJ Tips (Aug 2026)](https://www.digitaldjtips.com/alphatheta-reveals-pro-dj-link-security-flaw/); [RA news](https://ra.co/news/85749); [alphatheta-connect](https://github.com/chrisle/alphatheta-connect); [alphatheta-connect-rs](https://github.com/chrisle/alphatheta-connect-rs)
- ossia score shows the breadth a pro tool is expected to cover: OSC, MIDI, DMX, Spout, Syphon, NDI and shmdata — [ossia/score](https://github.com/ossia/score)

### Inferences
- [BK] OSC is a trivial, open UDP/TCP protocol (`rosc` in Rust, `oscpack`/`liblo` in C/C++). MIDI on Apple uses CoreMIDI, including Network MIDI/RTP-MIDI. Android uses `android.media.midi` (API 23+) and the NDK `AMidi` API (API 29+).
- [BK] DDP (Distributed Display Protocol, 3waylabs) is an open UDP protocol on port 4048, widely used by WLED, xLights and Falcon pixel controllers. It is more efficient than sACN for large pixel counts and needs no universes. Recommended alongside Art-Net/sACN for LED mapping.
- [BK] LTC: libltc (x42) is LGPL-3.0 and decodes from an audio input. Use dynamic linking to stay LGPL-compliant, or write a decoder from SMPTE 12M. On iOS, LGPL dynamic linking is awkward, so consider a clean-room decoder.
- The NDI mobile licensing ambiguity is a business risk. Before shipping NDI on iOS/Android, get written confirmation from sdk@ndi.video or licensing@ndi.video. Desktop NDI send/receive is safe under the royalty-free SDK if the attribution rules are followed.
- Ableton Link in a closed-source desktop app needs the proprietary licence (no public price). On iOS, LinkKit is free; on Android, the GPL C++ library is the only option unless Ableton licenses it proprietarily.
- The ETC sACN library's EtcPal has no iOS/Android port. On mobile, use Network.framework `NWConnectionGroup` (iOS) and Java/NDK sockets (Android), or a pure-Rust sACN implementation; packet formats are simple [BK].
- Pro DJ Link must be treated as hostile input, since its protocol was itself recently found vulnerable. Parse defensively and isolate it on the show VLAN.

### Gaps
- The exact 2026 NDI SDK exclusion list (only in the SDK download) and NDI Advanced pricing.
- Ableton Link proprietary licence terms and cost.
- DDP spec and libltc licence were not fetched this session (search budget).
- The Art-Net 4 spec details (ports, broadcast deprecation) were not fetched; the site points to a PDF.

---

## Q6. On-device ML runtimes cross-platform (ONNX Runtime EPs, Core ML/MLX, LiteRT, ExecuTorch, Windows ML); Rust/C++ access; size/latency on phones

### Takeaway
ONNX Runtime is the most portable single runtime callable from C/C++/Rust. It covers DirectML/TensorRT-RTX/QNN/OpenVINO on Windows (now also as a system component via Windows ML), Core ML on Apple, and NNAPI/QNN on Android. ExecuTorch 1.0 (Oct 2025) is the PyTorch-native alternative with production Core ML, Qualcomm, Vulkan and XNNPACK backends. Typical vision models used for calibration (depth, segmentation, keypoints) run in ~25–35 ms on recent iPhones and Macs through the Neural Engine.

### Cited Findings
- **ONNX Runtime 1.23**:
  - Added the EP Plugin API and dynamic download of execution providers. Dynamic download is "exclusively available in the WinML build and requires Windows 11 version 25H2 or later".
  - Removed the ROCm EP (use MIGraphX or Vitis AI) and added the NVIDIA TensorRT RTX EP.
  - The QNN EP supports QNN SDK 2.37.
  
  — [ORT v1.23.0 release](https://github.com/Microsoft/onnxruntime/releases/tag/v1.23.0)
- The ORT CoreML EP requires iOS 13+ or macOS 10.15+ and is still labelled "(preview)" in the EP list. The legacy `OrtSessionOptionsAppendExecutionProvider_CoreML` was deprecated in 1.20 in favour of the generic `AppendExecutionProvider("CoreML")`. NNAPI is still listed as an EP. QNN runs on Android and Windows devices with Snapdragon chips — [ORT CoreML EP](https://onnxruntime.ai/docs/execution-providers/CoreML-ExecutionProvider.html); [ORT EP list](https://onnxruntime.ai/docs/execution-providers/); [ORT QNN EP](https://onnxruntime.ai/docs/execution-providers/QNN-ExecutionProvider.html)
- **Windows ML GA** (~Sep 2025) ships a system-wide ONNX Runtime with CPU and DirectML by default. Vendor EPs (AMD Vitis AI, Intel OpenVINO, Qualcomm QNN, NVIDIA TensorRT) are separate packages registered at runtime through ExecutionProviderCatalog — [WindowsForum: Windows ML GA](https://windowsforum.com/threads/windows-ml-ga-production-ready-on-device-ai-runtime-for-windows-11.381965/)
- **ExecuTorch 1.0** (Oct 2025) moved out of beta. Production backends: XNNPACK (+Arm Kleidi) CPU, Apple Core ML, Qualcomm AI Engine (Hexagon NPU), Arm Ethos-U and Vulkan GPU. New backends include OpenVINO and Samsung Exynos. It has experimental native x86 Windows support. The latest release, v1.3.1, adds Vulkan on Linux/Windows desktop GPUs — [PyTorch blog: ExecuTorch 1.0](https://pytorch.org/blog/introducing-executorch-1-0/); [ExecuTorch v1.0.0 release](https://github.com/pytorch/executorch/releases/tag/v1.0.0); [ExecuTorch releases](https://github.com/pytorch/executorch/releases)
- ExecuTorch Vulkan is focused on Android GPUs, with FP32/FP16 and 8/4-bit quantised linear layers — [ExecuTorch 1.0 Vulkan docs](https://docs.pytorch.org/executorch/1.0/android-vulkan.html)
- **Latency example (Core ML)**: Apple's Depth Anything V2 Small has 24.8M parameters (99.2 MB as F32, 49.8 MB as F16). On the Neural Engine the F16 variant runs at 31.1 ms on an iPhone 12 Pro Max, 33.9 ms on an iPhone 15 Pro Max, 32.8 ms on an M1 Max and 24.58 ms on an M3 Max — [Hugging Face: apple/coreml-depth-anything-v2-small](https://huggingface.co/apple/coreml-depth-anything-v2-small)

### Inferences
- [BK] From Rust: the `ort` crate wraps ORT's C API, including CoreML, DirectML, QNN, NNAPI and TensorRT EPs. `candle`/`burn` are pure-Rust alternatives with weaker NPU access. From C++, ORT and ExecuTorch are both native. Core ML is reachable from Rust through `objc2` bindings, or by shipping a small Swift module.
- [BK] Apple MLX is Apple-silicon only (macOS; mlx-swift on iOS) and best for LLM/generative work, not cross-platform. LiteRT (formerly TFLite) has the best Android GPU/NPU delegate coverage, but it is a third runtime to maintain. Not verified this session.
- Practical choice: export models to ONNX and run ORT everywhere, with CoreML EP on Apple, DirectML or Windows ML on Windows, and QNN/NNAPI on Android. Keep ExecuTorch as plan B for Android Vulkan/NPU if ORT's NNAPI path underperforms; NNAPI itself was deprecated by Google in Android 15 [BK].
- Mapping ML tasks should run off the render thread or in a separate process: surface/feature detection for auto-calibration, depth estimation from the calibration camera, person segmentation for interactive masks, and beat/onset detection for audio-reactive LEDs. A ~30 ms model fits interactive calibration but not per-frame 60 fps inference on phones alongside video decode.

### Gaps
- No verified 2026 LiteRT, Android NNAPI-deprecation or QNN latency numbers on specific phones.
- The Windows ML GA date comes from a forum aggregator, not a Microsoft primary page (search budget).

---

## Q7. App store constraints (JIT/scripting, plugins, entitlements, file access), desktop distribution (signing, notarization, MSIX), pricing models

### Takeaway
On iOS/iPadOS:
- Downloaded executable code that adds features is banned (2.5.2).
- Interpreted scripts are allowed only if they don't change the app's purpose. HTML5/JS "plug-ins" are explicitly allowed under the developer's responsibility (4.7).
- **Licence keys cannot unlock features (3.1.1). Pro features must be sold through IAP**, except that US-storefront apps may link out to web purchases.

So a cross-platform licensing model has to treat iOS separately: IAP subscription or one-time unlock, plus 3.1.3(b) "multiplatform services" access for licences bought elsewhere, provided they are also sold as IAP. Desktop needs code signing (Apple notarization; Microsoft Artifact Signing or an OV/EV certificate) and signed updates. The CRA adds vulnerability-reporting duties in the EU.

### Cited Findings
- **2.5.2**: apps "may not… download, install, or execute code which introduces or changes features or functionality of the app, including other apps". The only exception is narrow, for educational code-teaching apps — [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- DPLA 3.3.1(B) (as quoted by third parties): "interpreted code may be downloaded to an Application but only so long as such code: (a) does not change the primary purpose… (b) does not bypass signing, sandbox, or other security features of the OS; and (c)… does not create a store or storefront for other apps". Enforcement in 2026 targets "vibe coding" apps; Apple removed "Anything" in March 2026 — [ptkd.com on 2.5.2](https://ptkd.com/journal/guideline-2-5-2-downloading-scripts-without-review); [Capgo (Oct 2026)](https://capgo.app/blog/how-to-pass-app-store-review-2026/); [BeeWare rejection example](https://github.com/beeware/briefcase/issues/1655)
- **4.7**: "Apps may offer certain software that is not embedded in the binary, specifically HTML5 and JavaScript mini apps and mini games, streaming games, chatbots, and plug-ins… You are responsible for all such software" — [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- **3.1.1**: features must be unlocked through IAP. "Apps may not use their own mechanisms to unlock content or functionality, such as license keys, augmented reality markers, QR codes…" Separately, "Apps distributed via the Mac App Store may host plug-ins or extensions that are enabled with mechanisms other than the App Store." Non-subscription apps can offer a trial through a Tier-0 non-consumable named "XX-day Trial" — [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- **US storefront**: the ban on "buttons, external links, or other calls to action" pointing to non-IAP purchasing "does not apply" to the United States storefront (3.1.1(a), 3.1.3) — [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- **3.1.3(b) Multiplatform Services**: apps may let users access content, subscriptions or features acquired on other platforms or the developer's website, "provided those items are also available as in-app purchases within the app". 3.1.3(c) Enterprise Services covers apps sold directly to organisations for their employees — [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- **3.1.2 subscriptions** must provide "ongoing value", last at least 7 days, and work across all the user's devices. When moving to subscriptions, "you should not take away the primary functionality existing users have already paid for" — [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- Apple Small Business Program: 15% commission for developers with ≤$1M in prior-year proceeds, or new to the store. Standard rates resume once the threshold is crossed. A 10% rate is mentioned for EU alternative-terms developers and "for subscriptions after their first year" — [Apple Small Business Program](https://developer.apple.com/app-store/small-business-program/)
- Google Play requires a declaration and review for foreground-service types, with free-text justification for `specialUse` (see Q4) — [Play Console Help 13392821](https://support.google.com/googleplay/android-developer/answer/13392821?hl=en)
- Microsoft Artifact Signing (formerly Trusted Signing) is a "fully managed, end-to-end signing solution" with certificates in FIPS 140-3 Level 3 HSMs and Basic/Premium SKUs. It supports Public Trust, Private Trust and test signing, and files never leave the endpoint (digest signing) — [Microsoft Learn: Artifact Signing overview (updated 2026-08)](https://learn.microsoft.com/en-us/azure/artifact-signing/overview)
- The Tauri updater mandates signature verification — [Tauri updater](https://v2.tauri.app/plugin/updater/)

### Inferences
- **Scripting/plugins on iOS**: bundle a script engine with no JIT [BK: iOS forbids JIT for third-party apps outside special debugging/EU alt-browser cases]. Lua, a QuickJS-style JS engine or a WASM interpreter (e.g., wasm3 or wasmi in interpreter mode) all work. User-authored effect scripts and shaders are acceptable as "interpreted code" that doesn't change the app's purpose. Shaders: compiling user GLSL/WGSL to Metal at runtime is a normal graphics API use [BK]. Native plugin bundles (dylibs) cannot be loaded on iOS; they are fine on desktop (and allowed via the Mac App Store's plug-in rule above).
- **Licensing across platforms**:
  - Desktop: offline signed licence file (perpetual + maintenance, or subscription).
  - iOS/iPadOS: IAP (non-consumable "Pro unlock" or auto-renewing subscription) plus account-based entitlement sync under 3.1.3(b), which requires an online account check at least once. In the US, a web-purchase link is allowed.
  - Android: Google Play Billing. [BK] Google's US user-choice and alternative-billing changes after Epic v. Google were not verified this session.
- [BK] macOS outside the Mac App Store: Developer ID signing, Hardened Runtime and notarization (`notarytool`) plus stapling are required for Gatekeeper. Distributing outside the MAS also avoids the MAS sandbox, which is hostile to low-level network config, multicast and raw device access. For a pro desktop render node, direct distribution (DMG/PKG) is the norm in this industry: TouchDesigner, Resolume and MadMapper all sell direct [BK].
- [BK] Windows: MSIX gives clean install and update but restricts drivers, services and some low-level access. Most AV software ships signed EXE/MSI installers instead. Artifact Signing builds SmartScreen reputation without EV hardware tokens.
- Pricing pattern in pro AV [BK]: perpetual licence plus paid upgrade or maintenance year (Resolume, MadMapper, Millumin), or subscription/rental (disguise, Notch). On the stores, subscriptions get 15% after the first year on Google [BK] and 15% via Apple's small-business program from day one.

### Gaps
- The official Apple DPLA 3.3.1(B) text was not fetched directly (quoted via third parties).
- Google Play 2026 billing and fee changes, and Mac App Store sandbox specifics for multicast and raw sockets, were not verified (search budget).
- Apple notarization requirements were not fetched (Apple docs render client-side).

---

## Q8. Reliability engineering for live shows (crash isolation, watchdogs, autosave, deterministic replay, show lock, graceful degradation, frame-drop monitoring, soak/fuzz/property/HIL testing, how disguise/Pixera/Watchout/grandMA do failover)

### Takeaway
Pro systems separate control from render. Renderers **hold their last state** when the controller dies, a supervisor restarts crashed services, and failover is either hot (a disguise Understudy taking over a failed Actor, with automatic matrix re-routing) or cold (a Watchout 7 spare renamed to the failed node). Outputs and DMX nodes are configured to hold last look. A new app should copy these patterns: process split, supervisor, hold-last-frame, a heartbeat with a configurable failover timeout, and versioned and checksummed autosave.

### Cited Findings
- **disguise d3Net**:
  - Roles: Director (master control and sync), Actors (output machines) and Understudies (backups assigned to specific targets).
  - d3Net handles timeline/playback sync, failover and Resource Transport, which keeps project state in sync between editors, actors, understudies and directors. It should be isolated from other networks.
  - Failover triggers: automatic on timeout (Failover Timeout in seconds, 0 = disabled), a remote transport command, a Session widget button, or the Failover API.
  - On failover, the Understudy assumes the failed machine's role and feeds and sends matrix commands to route outputs to itself. The session ignores further traffic from the failed machine.
  - Limits: automatic matrix-preset switching works with only one Understudy per target. ST 2110 IP-VFC addresses don't change on failover unless `copyIPVFCMulticastOnFailover` is set. RenderStream has its own failover rules.
  
  — [disguise: Failover](https://help.disguise.one/designer/networking/failover); [disguise: d3Net setup](https://help.disguise.one/designer/networking/setup-d3net); [disguise: RenderStream failover](https://download.disguise.one/workflows/renderstream/renderstream-failover); [disguise: IP-VFC ST2110](https://help.disguise.one/hardware/ip-vfc/ip-vfc-st2110); [disguise network config](https://help.disguise.one/designer/networking/disguise-system-network-configuration)
- **Watchout 7**:
  - Nodes are discovered by name, not IP, through multicast on UDP 3011/3012. This allows a "cold spare": rename the replacement to the failed node's name, with both machines never powered on at the same time. There is no automatic failover.
  - "Renderers maintain output if the Runner disconnects — the visual and audio renderers hold their last state, avoiding black screens".
  - "WATCHOUT Manager monitors all services and restarts any that crash."
  
  — [Dataton: Architectural differences WATCHOUT 6 vs 7](https://docs.dataton.com/guide/watchout/getting-started/architectural-differences-watchout-6-vs-7.html)
- Watchout 6-era practice (forum, older): a backup tier of displays playing in parallel with a matrix switcher or a second projector input. Running the same show file on main and backup "is going to create conflicts". The advice was to put the backup on its own switch to isolate timing signals — [Dataton forum: redundant playback](https://forum.dataton.com/topic/943-best-practice-for-redundant-show-playback-aka-backup/)
- Pixera: sync must be re-enabled and the render engine restarted after any display change. The GUI monitor stays out of the sync group, keeping the operator UI separate from the show outputs — [Pixera help](https://help.pixera.one/1214969-synchronize-outputs-genlock-framelock-setup)
- DMX nodes hold the last frame when the source stops (most Art-Net/sACN nodes, by default or as an option) — [Luminair support](https://support.luminair.app/hc/en-us/sections/360006721172-General)
- PresentMon shows which present path (composed vs Independent Flip) each swapchain uses, which makes it a frame-pacing diagnostic — [Microsoft Learn: DXGI flip model](https://learn.microsoft.com/en-us/windows/win32/direct3ddxgi/for-best-performance--use-dxgi-flip-model)
- The ETC sACN library runs Clang-Tidy, Klocwork and warnings-as-errors across MSVC/GCC/Clang, an example of protocol-library hygiene — [ETCLabs/sACN](https://github.com/ETCLabs/sACN)

### Inferences (engineering practices; mostly [BK], none contradicted by sources)
- **Process architecture**:
  1. A `supervisor` (tiny, no GPU, no plugins) launches and watches the other processes.
  2. `render-node` processes, one per GPU or output group, own the swapchains and video decode.
  3. An `io` process owns Art-Net, sACN, DDP, OSC, MIDI, LTC and NDI.
  4. A `ui/editor` process is separate.
  
  The processes communicate over shared-memory ring buffers or local sockets. The UI can crash or be killed mid-show without a black frame, matching Watchout 7's "renderers hold their last state".
- **Watchdog**: each worker sends a heartbeat every frame or every ~100 ms. If the supervisor misses N heartbeats it restarts the worker, which resumes from the last committed show state and timecode position. For the render node specifically, Windows and macOS keep the last scanned-out frame on screen while the process restarts only if the window survives. Prefer an in-process GPU-device-lost recovery path (`DXGI_ERROR_DEVICE_REMOVED`, wgpu device-lost callback) over a full process restart.
- **Hot backup** (disguise-style): a second render node runs the same timeline, locked to the primary through PTP or LTC/timecode plus a deterministic state machine. An operator- or timeout-triggered takeover sends matrix or switcher commands (Blackmagic Videohub/Lightware protocols). sACN has native source priority (0–200) and multi-source merge [BK: E1.31 priority field], so a backup output node can transmit at a lower priority and receivers take over automatically when the primary stops. This is the cheapest DMX failover available.
- **Determinism**: drive all show logic from a single monotonic show clock (timecode or PTP), not wall-clock or frame count. Make cue evaluation a pure function of (show file, clock, input events) so a backup node reproduces the primary's state. Record input event logs (OSC, MIDI, Art-Net-in, operator actions) with timestamps to enable deterministic replay of incidents.
- **State safety**: use autosave with an atomic write-temp-then-rename pattern, rolling versions, a content hash and a schema version, plus crash-consistent journaling of operator edits. "Show lock" mode freezes editing, disables OS sleep, screensavers, notifications and Windows Update reboots, and blocks the auto-updater and plugin loading. "Safe mode" starts with plugins and scripts disabled and outputs at the last known-good configuration.
- **Graceful degradation**: on frame-time overrun, drop optional effects, reduce the preview UI, then lower internal canvas resolution, before ever dropping output frames. Keep LED/DMX output on its own thread at a fixed rate (e.g., 44 Hz for DMX), independent of render fps.
- **Monitoring**: per-output present statistics (`IDXGISwapChain::GetFrameStatistics` [BK], Metal `MTLDrawable.presentedTime`), a dropped-frame counter, decode-queue depth, GPU temperature and clocks (NVML), and network packet rates per universe, exposed to a dashboard and the remote iPad.
- **Testing**:
  - Fuzz every parser: show files, HAP/NotchLC/MOV containers, OSC, Art-Net, sACN, Pro DJ Link, MIDI SysEx. Use cargo-fuzz/libFuzzer or OSS-Fuzz style.
  - Property-based tests for the timeline and merge logic (proptest/QuickCheck): "HTP merge is commutative", "cue at t is the same regardless of seek path".
  - 72-hour+ soak tests with memory and handle-count tracking (ASan/LSan, Instruments Leaks, Windows `GetProcessHandleCount`) and long-running video loops.
  - Hardware-in-the-loop: a bench with real projectors or capture cards checked by frame-hash, a USB-DMX analyser or a second machine sniffing sACN, and EDID hot-plug cycling with switchable HDMI/DP.
  - Chaos testing: kill the UI, render or io process mid-cue, pull Ethernet, unplug outputs.

### Gaps
- Pixera and grandMA3 backup/failover documentation could not be retrieved (search budget exhausted). From BK only: grandMA3 supports multi-station sessions with backup consoles taking over as session master; Pixera supports backup servers. Unverified.
- No public postmortems of media-server failures in live shows were found within budget.

---

## Q9. Security: show networks (Art-Net/sACN no auth), authenticated remote control (pairing, mTLS/Noise), plugin/script sandboxing, malicious project files, supply chain (SBOM, signed updates), offline licence enforcement, privacy

### Takeaway
Art-Net, sACN, OSC and Pro DJ Link have no authentication, so the defence is network segmentation plus an authenticated control plane between your own components. Pair the iPad with the render node using a Noise-protocol handshake (e.g., XX + PSK from a QR code) or mTLS with certificate pinning. Treat project files and network input as hostile, and fuzz them. Use Ed25519-signed offline licence files and signed updates. The EU CRA has required 24-hour reporting of actively exploited vulnerabilities since 2026-09-11, and SBOMs become mandatory on 2027-12-11.

### Cited Findings
- Real-world precedent: AlphaTheta disclosed (2026-08-08) that someone with access to a PRO DJ LINK network could view data on connected computers and on CDJ/XDJ media — [Digital DJ Tips](https://www.digitaldjtips.com/alphatheta-reveals-pro-dj-link-security-flaw/); [RA](https://ra.co/news/85749)
- disguise recommends keeping d3Net isolated from other networks for reliability and isolation from outside problems. Pixera: sync cards must never connect to a switch — [disguise d3Net setup](https://help.disguise.one/designer/networking/setup-d3net); [Pixera help](https://help.pixera.one/1214969-synchronize-outputs-genlock-framelock-setup)
- **Noise Protocol Framework** (rev 34, 2018-07-11) is "a framework for crypto protocols based on Diffie-Hellman key agreement":
  - XX transmits both static keys and gives mutual authentication when neither side knows the other's key in advance.
  - IK is for when the initiator already knows the responder's key.
  - KK is for when both sides know each other's keys.
  - `pskN` modifiers mix in a pre-shared symmetric key.
  
  — [Noise spec](https://noiseprotocol.org/noise.html)
- **Offline licensing** (Keygen as a reference design): licence files are "cryptographically signed using Ed25519 or 2048-bit RSA, and optionally encrypted using AES-256-GCM". Ed25519 is "our overall recommended scheme". Air-gapped activation works by moving files generated online onto the offline machine. Embedded expiry is immutable, so offline-use duration plus a grace period is preferred. Clock tampering is not addressed — [Keygen: offline licenses](https://keygen.sh/docs/choosing-a-licensing-model/offline-licenses/)
- On iOS, licence keys cannot unlock features; IAP is required (3.1.1) — [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- **EU Cyber Resilience Act**:
  - From 2026-09-11, manufacturers must report actively exploited vulnerabilities and severe incidents: an early warning within 24 h, a notification within 72 h, and a final report within 14 days of a fix being available.
  - This applies to products already on the market and includes vulnerabilities in third-party components.
  - Reports go through ENISA's Single Reporting Platform; sources disagree on whether it is live yet.
  - SBOM (Annex I) applies from 2027-12-11, in a machine-readable format covering at least top-level dependencies, kept for 10 years.
  
  — [EC: CRA reporting obligations](https://digital-strategy.ec.europa.eu/en/policies/cra-reporting); [Pan Innovation (Oct 2026)](https://www.paninnovation.com/en/blog/cyber-resilience-act-reporting-september-2026/); [sbomify CRA](https://sbomify.com/compliance/eu-cra/); [Anchore CRA SBOM](https://anchore.com/sbom/eu-cra/); [Element (conflicting on SRP status)](https://www.element.com/resources/articles/cyber-resilience-act-article-14-reporting-obligations-guide)
- Signed updates are enforced in Tauri, and Microsoft Artifact Signing keeps keys in FIPS 140-3 L3 HSMs — [Tauri updater](https://v2.tauri.app/plugin/updater/); [Artifact Signing](https://learn.microsoft.com/en-us/azure/artifact-signing/overview)
- Local network privacy prompts on iOS and macOS 15+ are user-visible permission gates for any LAN access — [TN3179](https://developer.apple.com/documentation/technotes/tn3179-understanding-local-network-privacy)

### Inferences
- **Show network design** [BK]:
  - Separate VLANs (or physical networks) for the control plane (UI↔render↔io), the lighting data plane (Art-Net/sACN/DDP) and media (NDI/ST 2110). Add a separate management/Internet path that is off during shows.
  - Bind protocol listeners to specific interfaces, never 0.0.0.0 on a venue's shared Wi-Fi.
  - Optional allow-lists by source IP and sACN CID for inbound control.
  - sACN source priority prevents accidental takeovers but is not a security control.
- **Remote control pairing**:
  1. The render node shows a QR code containing its static Noise public key, a one-time PSK and its IP:port.
  2. The iPad scans it (camera permission) and runs Noise `XXpsk3` (or `IKpsk2`, since the responder key comes from the QR).
  3. Both sides pin each other's static keys for future sessions (`KK`/`IK`).
  
  This needs no PKI and no Internet, so it works at Burning Man. Use Rust `snow` or a C Noise implementation [BK]. The alternative is mTLS with self-signed certs pinned at pairing (rustls) [BK]. Add roles (view-only, operator, admin) and a "show lock" that refuses destructive commands.
- **Plugin/script sandboxing** [BK]:
  - On desktop, run third-party native plugins out-of-process (crash and security isolation). Prefer WASM plugins (wasmtime with fuel/epoch limits and no WASI filesystem or network by default) for effects and generators.
  - User shaders: validate and translate through naga/SPIR-V tools, and put timeouts on GPU work (Windows TDR is the ultimate watchdog).
  - On iOS, interpreted WASM or Lua only.
- **Malicious project files** [BK]: a show file is a container of JSON/CBOR plus media. Enforce schema validation, size limits, no path traversal on extraction (zip-slip), no auto-executing scripts on open (prompt, or require a signed show), and run decoders (FFmpeg, HAP/Snappy, image libs) in the render or io worker so a decoder exploit doesn't own the supervisor. Fuzz all of it. Optionally sign show files with the author's key so venues can verify integrity.
- **Supply chain** [BK]:
  - SBOMs in CycloneDX/SPDX via `cargo-cyclonedx`/`syft`, with `cargo-audit`/`cargo-deny` licence and advisory gating (GPL/AGPL contamination checks matter: Ableton Link GPL, mizer AGPL, Splash GPL).
  - Reproducible builds, signed releases (Authenticode via Artifact Signing, Apple Developer ID plus notarization) and an update channel signed with an offline Ed25519 key separate from code-signing keys.
  - Delta updates must never auto-install during show lock.
- **Offline licence enforcement** [BK]:
  - An Ed25519-signed licence file containing customer, edition, perpetual-version cap or maintenance end date, optional machine binding (hash of stable IDs) and a grace period.
  - Verification happens fully offline, with no phone-home required to run a show.
  - For clock rollback, record a monotonic "last seen" timestamp in the licence store and accept skew within tolerance.
  - Hard rule: licence problems must never stop a running show. Degrade to a watermark after the show or block only editing, never output.
- **Privacy** [BK]: the calibration camera and microphone (audio-reactive input) need `NSCameraUsageDescription`/`NSMicrophoneUsageDescription` on Apple and runtime permissions on Android. Keep calibration images local by default, with no telemetry without opt-in (GDPR). Crash reports should be scrubbed of show-file content.

### Gaps
- No authoritative source found stating that Art-Net and sACN lack authentication. This is from spec knowledge [BK]. ESTA/TSP or ETC network-security guidance was not fetched.
- Whether ENISA's Single Reporting Platform is operational as of Oct 2026 is unclear: sources conflict.

---

## Q10. Recommended architecture patterns from similar products (desktop render node + mobile/tablet controller + calibration camera)

### Takeaway
The evidence points to a **distributed node architecture**. Desktop render/output nodes (Windows with RTX PRO for large multi-projector and genlocked shows; macOS for small and medium shows) run a headless-capable engine with process isolation. iPad and phone are **controllers, calibration cameras and preview clients**, and optionally a single-output "lite node" for small gigs. Android tablets serve the same roles. This matches disguise (Director/Actor/Understudy), Watchout 7 (Manager/Runner/renderers that hold state), Pixera (GUI kept out of the sync group) and iPad DMX apps, which rely on nodes holding last look. iOS's background-suspension rule makes mobile-as-sole-output-node unsafe.

### Cited Findings
- Control and render are separated in every pro system examined: disguise's Director/Actors/Understudies over d3Net, and Watchout 7's renderers that "hold their last state" if the Runner disconnects, with the Manager restarting crashed services — [disguise failover](https://help.disguise.one/designer/networking/failover); [Dataton WATCHOUT 7](https://docs.dataton.com/guide/watchout/getting-started/architectural-differences-watchout-6-vs-7.html)
- iOS apps cannot keep UDP I/O running in the background: Apple DTS says "I don't see a good path forward" — [Apple forums 822012](https://developer.apple.com/forums/thread/822012)
- An iPad external display is a non-interactive output scene, and from iOS 27 it must be registered as a scene accessory. iPad Pro M5 supports one external display at up to 6K60 — [moonlight-ios PR #4](https://github.com/jamaikak/moonlight-ios/pull/4); [Apple iPad Pro specs](https://www.apple.com/ipad-pro/specs/)
- Multi-projector genlock requires RTX PRO/Quadro plus Sync cards (Windows/Linux workstations); Mosaic supports up to 16 outputs per system — [Pixera help](https://help.pixera.one/1214969-synchronize-outputs-genlock-framelock-setup); [NVIDIA Mosaic](https://www.nvidia.com/en-us/design-visualization/solutions/nvidia-mosaic-technology/)
- Splash shows the classic open-source pipeline: a 3D model of the surface, projector intrinsic/extrinsic calibration, then blending and colour. It is limited to a single computer — [Splash docs](https://sat-mtl.gitlab.io/documentation/splash/en/)
- The Rust core + Flutter UI split is already used in an open-source lighting controller — [mizer](https://github.com/maxjoehnk/mizer)
- Core ML runs a 25M-parameter depth model in about 31–34 ms on iPhones, so on-device calibration assistance on the controller is feasible — [apple/coreml-depth-anything-v2-small](https://huggingface.co/apple/coreml-depth-anything-v2-small)

### Inferences (proposed concrete architecture)
- **Engine ("mapiko-core")**: Rust workspace (or C++20) containing:
  - Show model (CRDT- or op-log-based, so multiple controllers can edit and replay deterministically).
  - Timeline and cue engine driven by a single show clock (LTC, MTC, Ableton Link, PTP or internal).
  - Renderer on wgpu: warp meshes, Bézier/grid warps, soft-edge blending, masks, colour/gamma per projector, LED pixel-map sampling into DMX/DDP buffers.
  - Video subsystem: HAP family with native BC upload on desktop and Apple9+, plus an ASTC/CPU fallback. Platform hardware decoders for H.264/HEVC/AV1/ProRes through thin native shims (MF/D3D11, VideoToolbox, MediaCodec).
  - Protocol stack: Art-Net, sACN with priority-based failover, DDP, OSC, MIDI, LTC, NDI on desktop, Spout/Syphon on desktop only.
  - Node runtime split into supervisor, render and io processes.
- **Render node app (desktop)**: the engine plus a minimal local UI. egui is the cheapest option for an in-engine UI. A full editor UI can reuse the controller UI. It runs headless or kiosk under "show lock", outputs one borderless flip-model window per display (Windows) or a CAMetalLayer window per screen (macOS), with output identity bound to EDID + connector, and integrates NVIDIA Mosaic and RTX PRO Sync where present.
- **Controller app (iPad/iPhone/Android tablet/phone, and desktop as editor)**: one UI codebase.
  - Flutter is the most proven option for this split. Slint (royalty-free on mobile) and Compose Multiplatform are alternatives; SwiftUI plus Jetpack Compose is the fully native alternative.
  - It talks to nodes over a Noise-secured channel discovered by Bonjour/mDNS (Bonjour avoids the multicast entitlement [Apple says use Bonjour for discovery]).
  - Features: warp/blend editing with live preview, a low-resolution NDI/JPEG thumbnail stream from the node, cue triggering, and health dashboards.
  - Calibration camera mode uses AVFoundation/CameraX, the node projects structured-light patterns (Gray code) and ML assists. A foreground-only workflow, which is acceptable.
- **Lite node mode (iPad Pro M-series, iPhone 15+, Android 16 QPR3 devices)**: the same engine compiled for mobile drives one external display through `UISceneAccessory.externalNonInteractive` (iOS 27) or a Presentation/connected display (Android). It outputs Art-Net/sACN over a USB-C Ethernet adapter with the multicast entitlement. It carries explicit UI warnings: keep the app in the foreground, disable auto-lock, and configure nodes to hold last look. It is positioned for small gigs, festivals and "Burning Man" art cars, not as a primary for critical shows.
- **Why not one monolithic cross-platform app**: iOS forbids background output, gives one non-interactive external display and bans licence-key unlocks. Desktop needs multi-GPU, genlock and plugins. These constraints differ too much. A shared engine with different shells per role keeps one codebase for the hard parts (render, video, protocols) while respecting each platform's rules.
- **Build order**:
  1. Desktop render node: Windows first, for the GPU/genlock ecosystem, then macOS.
  2. iPad controller.
  3. iPad lite node.
  4. Android controller and lite node.
  5. Optional web viewer over WebGPU for monitoring only, since browsers can't emit Art-Net/sACN [BK].

### Gaps
- No public architecture write-ups from Resolume, MadMapper or HeavyM about their mobile companion apps were found within budget.
- Note for the report writer: the web-search budget for this run was exhausted (shared 200-search limit). Remaining gaps can be filled in a follow-up pass: Pixera/grandMA3 failover docs, Android Presentation API under connected displays, Google Play billing 2026, LiteRT, NDI mobile licence text, and Compose Multiplatform/React Native Skia status.
