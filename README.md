# MacStats

A modern, lightweight, native macOS menu bar app that unifies **Stats** and **Hot** in one cohesive glass interface — with full **English** & **Tiếng Việt** support and Universal (`arm64` + `x86_64`) compatibility for macOS 13.0+.

> **Tiếng Việt:** Ứng dụng thanh Menu Bar macOS hiện đại, kết hợp đầy đủ tính năng của **Stats** và **Hot** trong 1 app duy nhất — tích hợp nhiệt độ CPU/GPU/SoC/SSD/Pin, phát hiện throttling, CPU/RAM/GPU/Quạt (có chỉnh tốc độ quạt), Pin, Mạng, Ổ đĩa, hỗ trợ tự đổi giao diện theo phiên bản macOS và chuyển đổi nhanh English / Tiếng Việt.

---

## Features / Tính năng nổi bật

- **Independent Menu Bar Items / Tách từng chỉ số trên Menu Bar:** Toggle each module on/off independently (`Thermal`, `CPU`, `Memory`, `GPU`, `Fan`, `Battery`, `Power`, `Network`, `Disk`), pick minimalist **Stats**-style monochrome template styles (`Stacked Label` default, `Icon + Value`, `Value Only`, `Value + Bar`, `Compact`), and `⌘ + drag` to reorder freely.
- **Separated Battery & Power Monitoring:** Dedicated **Battery** (`%` charge, cycle count, health, charging status) and **Power** (`W` total system power, DC-in, CPU/GPU/Memory/Battery rails from AppleSMC with automatic battery power fallback) modules and popover tabs.
- **Thermal & Throttling (Hot replacement):** Apple Silicon (`IOHID` + `AppleSMC`) & Intel (`AppleSMC`) sensors grouped by category (P-Core, E-Core, GPU, SoC, SSD, Battery, Enclosure), Peak/Average headline modes, macOS Thermal Pressure, and `CPU Speed Limit` / `Scheduler Limit` throttling detection.
- **Fan Monitoring & Safe Control:** Live RPM, presets (`Auto`, `Silent`, `Balanced`, `Cool`, `Max`), custom RPM slider safely clamped to hardware `[min, max]` limits, admin authorization via native macOS prompt, and auto-restore on quit. Fanless Macs (e.g., MacBook Air M1/M2/M3) show a sleek **Passive Cooling** view.
- **OS-Adaptive Modern UI:** Uses native **Liquid Glass** (`GlassEffectContainer` + interactive glass & larger corner radii) on macOS 26/27+ and refined frosted vibrancy glass on macOS 13–15 (Ventura, Sonoma, Sequoia), automatically matching Light/Dark mode.
- **Native Wi-Fi–Style Popup:** Opens flush beneath the Menu Bar via native `NSMenu` (locking the Fullscreen Menu Bar visible like Apple's Wi-Fi menu), paired with Apple Menu Bar clock typography (`SF Pro Medium` monospaced digits) and a minimalist zero-lag Thermal summary with expandable sensor details.
- **Instant Bilingual Switching:** Switch between **English** and **Tiếng Việt** live inside the app without restarting.
- **Zero External Dependencies:** Pure Swift + SwiftUI + Swift Charts + AppKit + C hardware bridge (`IOKit`, `AppleSMC`, `libproc`, `CoreWLAN`, `Metal`).

---

## Download / Tải về

Download the latest universal installer (`MacStats-Universal.dmg` for both Apple Silicon & Intel Macs) from [Releases](https://github.com/minhtriett-01/MacStats/releases/latest), open it, and drag **MacStats.app** into **Applications**.

> **Note (ad-hoc signed):** If macOS Gatekeeper warns on first launch, right-click **MacStats.app → Open**, or run:
> ```bash
> xattr -dr com.apple.quarantine /Applications/MacStats.app
> ```

---

## Build & Install / Cách build & cài đặt

```bash
# Run unit tests
swift test

# Build Universal .app (Apple Silicon + Intel)
chmod +x scripts/build_app.sh scripts/build_dmg.sh
./scripts/build_app.sh --universal

# Optional: Install directly to /Applications (or --relaunch to update & restart)
./scripts/build_app.sh --universal --install
./scripts/build_app.sh --universal --relaunch

# Package distributable DMG
./scripts/build_dmg.sh
```

### Live Hardware Diagnostics (CLI)

```bash
./build/MacStats.app/Contents/MacOS/MacStats --diagnostics
```

---

## Requirements / Yêu cầu hệ thống

- macOS 13.0 (Ventura) or newer (tested on macOS 15 Sequoia, ready for macOS 26 Tahoe).
- Apple Silicon (M1–M4) or Intel Mac (`Universal` binary).
