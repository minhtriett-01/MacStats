# MacStats

[![Latest Release](https://img.shields.io/github/v/release/minhtriett-01/MacStats?label=release)](https://github.com/minhtriett-01/MacStats/releases/latest)
[![macOS 13.0+](https://img.shields.io/badge/macOS-13.0%2B-000000?logo=apple&logoColor=white)](https://github.com/minhtriett-01/MacStats/releases/latest)
[![Universal](https://img.shields.io/badge/architecture-Universal%20(Apple%20Silicon%20%26%20Intel)-0A84FF)](https://github.com/minhtriett-01/MacStats/releases/latest)
[![Swift 5.10+](https://img.shields.io/badge/Swift-5.10%2B-F05138?logo=swift&logoColor=white)](Package.swift)
[![Zero Dependencies](https://img.shields.io/badge/dependencies-zero-34C759)](Package.swift)
[![EN / VI](https://img.shields.io/badge/language-EN%20%2F%20VI-5856D6)](#highlights)

A lightweight, native macOS menu bar hardware monitor that unifies **Stats** and **Hot** in one OS-adaptive glass interface — with separated **Battery** and **Power** monitoring, dynamic hardware sensor discovery, and instant **English / Tiếng Việt** switching.

> **Tiếng Việt:** Ứng dụng thanh Menu Bar macOS gọn nhẹ, viết thuần Swift/AppKit/SwiftUI (không dùng thư viện ngoài), hợp nhất đầy đủ tính năng của **Stats** và **Hot** trong một giao diện duy nhất — hỗ trợ toàn bộ máy **Mac Apple Silicon (dòng M) và Intel**, tự động thích ứng giao diện theo phiên bản macOS (frosted glass trên macOS 13–15, Liquid Glass trên macOS 26/27+), popup dạng menu Wi-Fi gốc của Apple (không bị ẩn/cắt khi mở Fullscreen), tách riêng Pin (`%`) & Công suất (`W`), xem nhiệt độ tối giản kèm mở rộng chi tiết theo nhu cầu, điều khiển quạt an toàn và chuyển đổi ngôn ngữ **English / Tiếng Việt** trực tiếp.

---

## Highlights

- **Minimalist Menu Bar (Stats-inspired):** Toggle each module independently, use monochrome template icons paired with Apple Menu Bar clock typography (`SF Pro Medium` with monospaced digits), pick from 5 display styles (`Stacked Label` default, `Icon + Value`, `Value Only`, `Value + Bar`, `Compact`), and reorder freely with `⌘ + drag`.
- **Native Wi-Fi–Style Popup:** Opens flush beneath the Menu Bar via native `NSMenu` so it locks the Fullscreen Menu Bar visible — no clipping or auto-hiding in Fullscreen spaces — inside a compact, easy-to-read layout.
- **Thermal & Throttling (Hot replacement):** Dynamically discovers sensors via `IOHIDEventSystemClient` and `AppleSMC`. Opens to a minimalist, zero-lag summary by default with on-demand expandable sensor details, Peak/Average headline modes, macOS Thermal Pressure, and `CPU Speed Limit` / `Scheduler Limit` throttling detection.
- **Separated Battery & Power Modules:** Monitor **Battery** (`%` charge, cycle count, health, charging state) and **Power** (`W` total system power, DC-in, CPU/GPU/Memory/Battery rails from `AppleSMC` with automatic battery power fallback) independently on the Menu Bar and in Settings.
- **Fan Monitoring & Safe Control:** Live RPM, presets (`Auto`, `Silent`, `Balanced`, `Cool`, `Max`), custom RPM slider safely clamped to hardware `[min, max]` bounds, native macOS admin authorization prompt, and automatic restore to `Auto` on quit. Fanless Macs (such as MacBook Air) display a clean **Passive Cooling** view.
- **OS-Adaptive UI & Native Settings:** Automatically adapts to the running macOS version — refined frosted vibrancy glass on macOS 13–15 (Ventura, Sonoma, Sequoia) and native **Liquid Glass** (`GlassEffectContainer`, interactive glass, larger corner radii) on macOS 26/27+ — paired with a native macOS System Settings (`Form(.grouped)`) window.
- **Live Bilingual UI & Zero Dependencies:** Switch between **English** and **Tiếng Việt** instantly without restarting. Built purely with Swift, SwiftUI, Swift Charts, AppKit, and a minimal C hardware bridge (`IOKit`, `AppleSMC`, `libproc`, `CoreWLAN`, `Metal`).

---

## Modules

| Module | What it monitors / controls |
| --- | --- |
| **Thermal** | Dynamic CPU, GPU, SoC, SSD, Battery, and enclosure sensors; Peak/Average headline modes; Thermal Pressure; throttling detection; expandable detail list |
| **CPU** | Total and per-core utilization (P-core / E-core aware), system vs. user breakdown, load averages, top processes |
| **Memory** | Memory usage, pressure level, wired/active/compressed/swap breakdown |
| **GPU** | Utilization, GPU telemetry via `Metal` / `IOKit` |
| **Fan** | Live RPM, safe clamped custom RPM control & presets (`Auto`, `Silent`, `Balanced`, `Cool`, `Max`), Passive Cooling view on fanless Macs |
| **Battery** | Charge percentage, charging status, cycle count, health, time remaining |
| **Power** | Total system wattage (`W`), DC-in, CPU/GPU/Memory/Battery power rails from `AppleSMC` with automatic battery power fallback |
| **Network** | Live download/upload throughput, connection details, optional Wi-Fi SSID (via Location permission) |
| **Disk** | Storage usage, available space, read/write throughput |

---

## Compatibility & Requirements

| Requirement | Supported |
| --- | --- |
| **Hardware** | **All Apple Silicon (M-series: M1, M2, M3, M4, M5 & future M-series) and Intel Macs** via a single Universal (`arm64` + `x86_64`) binary |
| **Operating System** | **macOS 13.0 (Ventura) or newer** — frosted vibrancy glass on macOS 13–15 (Ventura, Sonoma, Sequoia); native **Liquid Glass** UI on macOS 26/27+ |
| **Build from Source** *(optional)* | Xcode or Command Line Tools with Swift 5.10+ |

> **Why it works across Mac generations:** Temperature and power sensors are discovered dynamically at runtime (`IOHIDEventSystemClient` + `AppleSMC` `#KEY` scan) instead of being hardcoded to a specific chip generation.

---

## Download & Install

1. Download **`MacStats-Universal.dmg`** from the [Latest Release](https://github.com/minhtriett-01/MacStats/releases/latest).
2. Open the DMG and drag **`MacStats.app`** into **`Applications`**.
3. Launch **MacStats** from `Applications` or Spotlight.

> **Gatekeeper note (ad-hoc signed):** Because the release binary is ad-hoc signed, macOS may warn on first launch. Right-click **`MacStats.app` → Open**, or clear the quarantine flag:
> ```bash
> xattr -dr com.apple.quarantine /Applications/MacStats.app
> ```

---

## Build from Source

```bash
# Clone the repository
git clone https://github.com/minhtriett-01/MacStats.git
cd MacStats

# Run unit tests
swift test

# Build Universal .app (Apple Silicon + Intel)
chmod +x scripts/build_app.sh scripts/build_dmg.sh
./scripts/build_app.sh --universal

# Optional flags:
#   --current-arch   Build for the current Mac architecture only
#   --install        Copy MacStats.app into /Applications
#   --relaunch       Install to /Applications and restart the running app
./scripts/build_app.sh --universal --relaunch

# Package distributable DMG (build/MacStats-Universal.dmg)
./scripts/build_dmg.sh
```

### Live Hardware Diagnostics (CLI)

Inspect detected hardware sensors and live readings directly from Terminal:

```bash
./build/MacStats.app/Contents/MacOS/MacStats --diagnostics
```

---

## Project Structure

```text
MacStats/
├── Package.swift                  # SwiftPM manifest (macOS 13.0+, zero external dependencies)
├── Sources/
│   ├── CHardwareBridge/           # C bridge for IOKit, IOHID & AppleSMC access
│   ├── MacStatsCore/
│   │   ├── Hardware/              # Sensor collectors, SMC reader, fan & power readers
│   │   ├── Models/                # Snapshots, ring buffers, settings models
│   │   ├── Formatting/            # Value & unit formatters
│   │   └── Localization/          # English / Tiếng Việt strings
│   └── MacStats/
│       ├── AppDelegate.swift      # App lifecycle & native menu bar integration
│       ├── MacStatsApp.swift      # Entry point
│       ├── MenuBar/               # Menu bar items & native NSMenu popup
│       ├── Theme/                 # OS-adaptive tokens (macOS 13–15 & 26/27+ Liquid Glass)
│       └── Views/                 # Popover tabs, Thermal summary/details & System Settings UI
├── Tests/
│   └── MacStatsTests/             # SMC/sensor, ring buffer/settings, localization & formatting tests
└── scripts/
    ├── build_app.sh               # Release build, Info.plist, icon & ad-hoc signing
    ├── build_dmg.sh               # Distributable Universal DMG packager
    └── generate_icon.swift        # Procedural AppIcon.icns generator
```
