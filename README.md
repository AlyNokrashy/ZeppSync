# ZeppSync 🚀

An open-source, native iOS application built with **Swift**, **SwiftUI**, **CoreBluetooth**, and **HealthKit** designed to unlock the full potential of the **Amazfit Helio Ring, Helio Strap, and the broader Zepp / Huami wearable ecosystem**.

**ZeppSync** bridges the gap between Amazfit hardware and the Apple Health ecosystem by handling authentication, local Bluetooth Low Energy (BLE) handshakes, cryptographic session negotiation, chunked metric extraction, and direct synchronization to **Apple HealthKit** completely on-device.

---

## 🎯 Core Objective: Unlocking Bevel, Athlytics & Advanced Recovery

The primary objective of ZeppSync is to accurately extract and sync raw **Heart Rate Variability (HRV)**, **Resting Heart Rate (RHR)**, and **Sleeping Skin/Body Temperature** directly into **Apple Health**, unlocking the full potential of leading recovery and readiness apps such as:

* **[Bevel](https://www.bevel.health/)** (formerly Superscale)
* **[Athlytics](https://www.athlyticsapp.com/)**
* **Superset** / **Gentler Streak**

These advanced health analytics platforms require granular nocturnal HRV (both SDNN and iOS 18+ RMSSD), true sleep-correlated resting heart rate, and wrist/skin temperature baselines to calculate accurate **Daily Recovery Scores, Strain, Sleep Performance, and Training Readiness**. Without ZeppSync, Amazfit health data often remains trapped within proprietary cloud dashboards or syncs incompletely. ZeppSync delivers pristine raw samples directly into HealthKit so your favorite analytics apps work just like they would with a Whoop strap, Oura ring, or Apple Watch.

---

## 🤝 Using Zepp and ZeppSync Together (Companion Workflow)

**Zepp and ZeppSync are designed to be used together to get the best, most complete data from your hardware:**

* **Official Zepp App:** Retain it on your phone for device firmware updates, hardware settings, AGPS satellite data sync, watch faces, and factory calibration.
* **ZeppSync:** Use it daily for seamless, direct-from-hardware extraction of your raw nocturnal biometric streams (HRV, RHR, Skin Temp, SpO2, Respiratory Rate) and instant synchronization into Apple Health.

> [!IMPORTANT]
> ### 🔑 First-Time Login Notice: Don't Worry About the Zepp Logout!
> When you log into ZeppSync for the very first time to extract your device's unique Bluetooth `auth_key`, the official Zepp app on your phone will temporarily log out. This happens because Zepp's cloud backend permits only one active mobile session token at a time.
>
> **Do not worry! Just open the official Zepp app and log right back in.**
>
> Once ZeppSync captures your 16-byte `auth_key` and saves it securely to your **iOS Keychain**, ZeppSync **never needs to contact the cloud again**. From that moment forward, ZeppSync connects 100% locally to your ring or strap over Bluetooth. You can use **both apps simultaneously** on the same iPhone on a daily basis with zero conflicts!

---

## 📱 App Screenshots

<p align="center">
  <img src="screenshots/dashboard.jpg" width="31%" alt="ZeppSync Health Dashboard" />
  &nbsp;
  <img src="screenshots/settings.png" width="31%" alt="ZeppSync Settings & Sync Preferences" />
  &nbsp;
  <img src="screenshots/bluetooth.png" width="31%" alt="ZeppSync Bluetooth Device Management" />
</p>

<p align="center">
  <em>Left: Live Health Dashboard &bull; Center: Settings &amp; Apple Health Sync Toggles &bull; Right: Device Management &amp; Hardware Controls</em>
</p>

---

## 📑 Table of Contents

- [Core Objective: Bevel & Athlytics Recovery Sync](#-core-objective-bevel--athlytics-recovery-sync)
- [Using Zepp & ZeppSync Together (Companion Workflow)](#-using-zepp--zeppsync-together-companion-workflow)
- [App Screenshots](#-app-screenshots)
- [Overview & Key Features](#-overview--key-features)
- [Supported Devices](#-supported-devices)
- [System Architecture](#-system-architecture)
- [How the App Works (End-to-End Lifecycle)](#-how-the-app-works-end-to-end-lifecycle)
  - [1. Dynamic Cloud Authentication & Token Extraction](#1-dynamic-cloud-authentication--token-extraction)
  - [2. BLE Discovery & Connection Lifecycle](#2-ble-discovery--connection-lifecycle)
  - [3. Cryptographic Handshake & Session Key Derivation](#3-cryptographic-handshake--session-key-derivation)
  - [4. Huami Chunked 2021 Transport Framing](#4-huami-chunked-2021-transport-framing)
  - [5. Biometric Stream Extraction & Decoding](#5-biometric-stream-extraction--decoding)
  - [6. Sleep Interval Clustering & Apple HealthKit Export](#6-sleep-interval-clustering--apple-healthkit-export)
- [BLE Protocol & Characteristic Reference](#-ble-protocol--characteristic-reference)
- [Security & Privacy Architecture](#-security--privacy-architecture)
- [User Interface & Design System](#-user-interface--design-system)
- [Project Structure](#-project-structure)
- [Building & Setup Requirements](#-building--setup-requirements)
- [Troubleshooting & FAQs](#-troubleshooting--faqs)
- [Acknowledgments & References](#-acknowledgments--references)
- [License](#-license)

---

## ✨ Overview & Key Features

* **100% Native Swift Architecture:** Built from the ground up without third-party frameworks using standard Apple technologies (`SwiftUI`, `CoreBluetooth`, `Combine`, `CommonCrypto`, and `HealthKit`).
* **Dynamic Zero-Config Pairing:** Enter your Zepp credentials once; the app automatically negotiates with the cloud endpoints, extracts your device's unique 16-byte `auth_key`, stores it securely in the **iOS Keychain**, and auto-terminates the cloud session.
* **On-Device Cryptographic Session Handshake:** Implements the proprietary Huami `sect163k1` Elliptic Curve Diffie-Hellman (ECDH) key exchange and AES-128 authentication locally over Bluetooth.
* **Direct Raw Biometric Extraction:** Decodes chunked binary telemetry streams directly from the hardware for:
  * **Heart Rate Variability (HRV):** Standard Deviation of NN intervals (SDNN) & Root Mean Square of Successive Differences (RMSSD).
  * **Skin / Body Temperature:** Decoded in 0.01°C precision and averaged across core sleep sessions.
  * **Resting Heart Rate (RHR):** Timed resting pulse correlated to sleep cycles.
  * **Sleep Respiratory Rate:** Nocturnal respiration rate in breaths per minute (rpm).
  * **Blood Oxygen (SpO2):** Nocturnal and spot oxygen saturation percentages.
  * **Activity & Steps:** Minute-level step count, movement intensity, and activity categorization.
* **Intelligent Sleep Window Clustering:** Algorithmic clustering (`extractCoreSleep`) isolates genuine sleep intervals from continuous telemetry to provide clean, unpolluted nighttime metrics.
* **Complete Apple HealthKit Integration:** Granular sample export using `HKQuantitySample` with deduplication (`HKMetadataKeySyncIdentifier`). Supports iOS 18+ RMSSD metrics.
* **Background State Restoration:** Supports `bluetooth-central` background modes with `CBCentralManager` state restoration to resume data synchronization seamlessly when running in the background.
* **Device Control & Haptics:** Built-in "Find Device" feature that triggers ring/strap vibration commands over encrypted chunked endpoints or standard Alert Level profiles.

---

## ⌚ Supported Devices

ZeppSync is engineered for Amazfit / Zepp OS hardware running modern Huami BLE firmware, including:

| Device Category | Models |
| :--- | :--- |
| **Smart Rings & Straps** | Amazfit Helio Ring, Amazfit Helio Strap, Helio Strap Pro |
| **Balance & Lifestyle** | Amazfit Balance, Balance 2, Balance 3, Balance Ultra |
| **Performance & Running** | Amazfit Cheetah, Cheetah Pro, Cheetah 2 Pro, Cheetah 2 Ultra |
| **Outdoor & Rugged** | Amazfit T-Rex 3, T-Rex 3 Pro (44mm/48mm), T-Rex Ultra 2 |
| **Active & Everyday** | Amazfit Active, Active 2 Round, Active 2 Square, Active 3 Premium, Active Max |
| **Bip Series** | Amazfit Bip, Bip 6, Bip Max |

---

## 🏛️ System Architecture

The application is structured in modular functional layers separating presentation, hardware communication, cryptography, binary parsing, and health data storage:

```mermaid
flowchart TD
    subgraph UI ["Presentation Layer (SwiftUI)"]
        RootView["HelioDirectRootView"]
        SyncTab["Sync Dashboard & Metric Cards"]
        SettingsTab["Settings & Sync Toggles"]
        RadarView["RadarAnimationView"]
        SyncSheet["SmartHealthSyncSheet"]
    end

    subgraph State ["Coordination & State Layer"]
        VM["HelioDirectViewModel (ObservableObject)"]
    end

    subgraph Auth ["Authentication & Cloud Engine"]
        ZeppAuth["ZeppAuthClient (huami-token flow)"]
        Keychain["HelioKeychain (iOS Keychain Storage)"]
    end

    subgraph BLE ["Bluetooth Transport & Crypto Engine"]
        CBCentral["CBCentralManager (CoreBluetooth)"]
        ECDH["HuamiECDH (sect163k1 Binary Curve)"]
        AES["AES128 (ECB / CBC PKCS#7)"]
        ChunkEncoder["HuamiChunkedEncoder (MTU 247)"]
        ChunkDecoder["HuamiChunkedDecoder (Reassembly)"]
    end

    subgraph DataEngine ["Data Parsing & Processing Engine"]
        Parser["HelioLegacyParser (Binary Stream Parsing)"]
        SleepCluster["extractCoreSleep (Sleep Window Clustering)"]
    end

    subgraph Storage ["System Integration Layer"]
        HealthStore["HealthManager (HKHealthStore)"]
        AppleHealth[("Apple HealthKit")]
    end

    RootView --> VM
    VM --> ZeppAuth
    ZeppAuth --> Keychain
    Keychain -. Stored AuthKey .-> VM
    VM --> CBCentral
    CBCentral <--> ECDH
    CBCentral <--> AES
    CBCentral <--> ChunkEncoder
    CBCentral <--> ChunkDecoder
    CBCentral --> Parser
    Parser --> SleepCluster
    SleepCluster --> HealthStore
    HealthStore --> AppleHealth
```

---

## 🔬 How the App Works (End-to-End Lifecycle)

### 1. Dynamic Cloud Authentication & Token Extraction
To pair securely over Bluetooth, Amazfit hardware requires a 16-byte cryptographic `auth_key`. Instead of requiring users to run Python CLI scripts or proxy Android backups, ZeppSync handles this dynamically:
1. **Encrypted Token Request:** The app submits your login credentials to `https://api-user-us2.zepp.com/v2/registrations/tokens`. The payload is encrypted using AES-128-CBC with PKCS#7 padding using Huami's static registration key (`xeNtBVqzDc6tuNTh`) and IV (`MAAAYAAAAAAAAABg`).
2. **HTTP 303 Redirect Interception:** Using a custom `URLSessionTaskDelegate` (`ZeppNoRedirectDelegate`), the app intercepts the HTTP 303 redirect response without following it, extracting the OAuth `access` and `refresh` tokens directly from the `Location` query string.
3. **App Session Exchange:** An access token is exchanged via `https://api-mifit-us3.zepp.com/v2/client/login` to obtain an `app_token` and `user_id`.
4. **Device Registry Query:** The app queries `/users/{userID}/devices` with the `app_token` header. It locates the active device record, extracts the 16-byte `auth_key` from the embedded `additionalInfo` payload, and permanently stores it in the **iOS Keychain** under service `ZeppSync.AmazfitHelio`.
5. **Session Invalidation:** ZeppSync immediately issues an official logout call (`/v1/client/logout`) so the cloud credentials are not left lingering.

### 2. BLE Discovery & Connection Lifecycle
* **Scanning:** `CBCentralManager` listens for peripherals advertising names containing `helio`, `amazfit`, or `zepp`.
* **State Restoration:** Initialized with `CBCentralManagerOptionRestoreIdentifierKey: "com.zeppsync.centralManager"`. When the app is suspended or terminated by iOS, the system preserves and restores the peripheral connection upon wake-up.
* **Auto-Reconnect:** On launch or foregrounding, ZeppSync reads the last paired UUID from `UserDefaults` (`amazfit.helio.last_peripheral_id`) and calls `central.retrievePeripherals(withIdentifiers:)` for instant zero-latency reconnection without a full scan.

### 3. Cryptographic Handshake & Session Key Derivation
Once connected to the device's GATT server, ZeppSync negotiates an encrypted session on the **Chunked Read/Write** characteristics:
1. **Ephemeral Key Generation:** `HuamiECDH` creates a random 24-byte private key and derives a 48-byte public key on the Koblitz binary curve **`sect163k1`** ($y^2 + xy = x^3 + ax^2 + b$).
2. **Public Key Transmission:** ZeppSync sends `[0x04, 0x02, 0x00, 0x02] + authPub` to chunked endpoint `0x0082`.
3. **Salt & Remote Key Receipt:** The wearable responds with a 16-byte random salt and its own 48-byte public key.
4. **Shared Secret & Session Key:**
   * Both sides compute the shared curve point $S = \text{priv} \times \text{remotePub}$.
   * ZeppSync derives the 16-byte `session_key` by XORing bytes $8..23$ of the shared secret with the device's stored 16-byte `auth_key`:
     $$\text{session\_key}[i] = S[i + 8] \oplus \text{auth\_key}[i] \quad (0 \le i < 16)$$
5. **Mutual Verification:** ZeppSync encrypts the 16-byte salt twice—once with `auth_key` (AES-128-ECB) and once with `session_key` (AES-128-ECB)—and transmits `[0x05] + enc1 + enc2`. The device validates both blocks and returns status `0x01` (Authentication Success).

### 4. Huami Chunked 2021 Transport Framing
Communications larger than a single BLE packet use the **Huami Chunked 2021 framing protocol** (`HuamiChunkedEncoder` and `HuamiChunkedDecoder`):
* **MTU Size:** Negotiated up to 247 bytes.
* **First Chunk Header (11 bytes):**
  `[0x03, flags, 0x00, handle, count, declaredLength (4 bytes LE), endpoint (2 bytes LE)]`
* **Continuation Chunks (5 bytes):**
  `[0x03, flags, 0x00, handle, count]`
* **Encrypted Framing:** For protected commands (e.g., vibration / find device on endpoint `0x001A`):
  * Payload structure: `payload || sequenceNumber (4B LE) || CRC32 (4B LE)` padded to a multiple of 16 bytes.
  * Encrypted with AES-128-ECB using a dynamic per-handle key:
    $$\text{messageKey}[i] = \text{sessionKey}[i] \oplus \text{handle}$$

### 5. Biometric Stream Extraction & Decoding
Health metrics are fetched via the **Legacy Activity Control** (`0x0004`) and **Activity Data** (`0x0005`) characteristics across sequential opcodes:

```mermaid
sequenceDiagram
    autonumber
    participant App as ZeppSync (iOS)
    participant Dev as Helio Ring / Strap

    App->>Dev: Write Control [0x01, TypeCode, StartDateBytes (HuamiTime)]
    Dev-->>App: Notify Control [0x10, 0x01, Status, ExpectedBytes, ActualStartDate]
    App->>Dev: Write Control [0x02] (Request Data Stream)
    loop Data Packets
        Dev-->>App: Notify Data [RollCounter, Byte0, Byte1, ..., ByteN]
    end
    Dev-->>App: Notify Control [0x10, 0x02, Status] (Transfer Finished)
    App->>Dev: Write Control [0x03, 0x09] (Acknowledge Round)
    Note over App: Parse buffer & advance fetch window if multi-day
```

#### Supported Opcode Formats:
- **`0x01` (Activity / Steps):** Packets formatted in 4-byte or 8-byte frames: `[kind, intensity, steps, heartRate]`.
- **`0x25` (Blood Oxygen / SpO2):** 65-byte records containing a 4-byte timestamp and SpO2 percentage reading.
- **`0x2E` (Skin / Body Temperature):** 8-byte records containing a 4-byte timestamp and a little-endian signed 16-bit integer representing temperature in hundredths of a degree Celsius ($T = \text{raw} / 100.0$).
- **`0x38` (Sleep Respiratory Rate):** 8-byte frames containing a 4-byte timestamp and respiration rate in breaths per minute.
- **`0x3A` (Resting Heart Rate):** 6-byte frames containing a 4-byte timestamp and resting heart rate in BPM.
- **`0x49` (Heart Rate Variability / HRV):** 6-byte frames containing a 4-byte timestamp and raw HRV value in milliseconds.

### 6. Sleep Interval Clustering & Apple HealthKit Export
Continuous skin temperature and resting heart rate data require context to be meaningful:
* **`extractCoreSleep`:** ZeppSync inspects high-frequency nighttime biometric samples (HRV and Temperature). Samples separated by less than 2 hours are grouped into cohesive sessions. The longest cluster is designated as the **Core Sleep Session**.
* **Skin Temperature Mapping:** Nocturnal skin temperature samples within the detected sleep window are averaged and written to Apple HealthKit as an aggregate `HKQuantityTypeIdentifier.bodyTemperature` sample matching the sleep duration.
* **HRV Export:** Recorded as `HKQuantityTypeIdentifier.heartRateVariabilitySDNN` and (on iOS 18+) `HKQuantityTypeIdentifierHeartRateVariabilityRMSSD`.
* **Idempotency:** Every written sample includes a deterministic `HKMetadataKeySyncIdentifier` (e.g. `helio_hrv_<timestamp>`), preventing duplicate records if a sync is re-run.

---

## 📡 BLE Protocol & Characteristic Reference

### GATT Services & Characteristics

| Characteristic | UUID | Description |
| :--- | :--- | :--- |
| **Chunked Write** | `00000016-0000-3512-2118-0009af100700` | Write outgoing chunked commands & auth |
| **Chunked Read** | `00000017-0000-3512-2118-0009af100700` | Notify incoming chunked responses & auth replies |
| **Activity Control** | `00000004-0000-3512-2118-0009af100700` | Query start dates, request data, and send ACKs |
| **Activity Data** | `00000005-0000-3512-2118-0009af100700` | High-bandwidth incoming binary metric stream |
| **Heart Rate Live** | `00002A37-0000-1000-8000-00805F9B34FB` | Standard Bluetooth SIG Live Heart Rate Measurement |
| **Battery Level** | `00002A19-0000-1000-8000-00805F9B34FB` | Standard Bluetooth SIG Battery Level percentage |
| **Alert Level** | `00002A06-0000-1000-8000-00805F9B34FB` | Fallback device vibration and alerts |
| **Device Info** | `2A24`, `2A25`, `2A26`, `2A27`, `2A28`, `2A29` | Model, Serial, Firmware, Hardware, Software, Mfg |

---

## 🔒 Security & Privacy Architecture

* **Zero Cloud Data Telemetry:** ZeppSync connects to the internet strictly during the one-time authentication step to extract your BLE token from Zepp's API. Health metrics are never uploaded to any remote server.
* **Apple Keychain Hardening:** The 16-byte Bluetooth `auth_key` is stored using `kSecClassGenericPassword` with accessibility attribute `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`.
* **Immediate Cloud Invalidation:** As soon as the device tokens are fetched, the session is cleanly closed on Zepp's authentication backend.
* **Local Cryptography:** All Diffie-Hellman operations, session derivation, and AES encryption routines run in-process on your iPhone.

---

## 🎨 User Interface & Design System

* **Whoop-Inspired Dark Palette:** Features a customized deep aesthetic with pitch-dark backgrounds (`#0A0B0E`), elevated charcoal card surfaces (`#14161B`), subtle border strokes, and dual-layer shadows.
* **Adaptive Light Mode:** Flawlessly transitions to clean iOS system grouped styling with adaptive contrast and tinted glass navigation buttons.
* **Radar Animation View:** Native pulse animations during peripheral scanning.
* **Smart Health Sync Sheet:** Interactive sync modal featuring animated cloud transfer graphics, estimated transfer countdowns, and real-time progress indicators.
* **Built-in Diagnostic Terminal:** An in-app terminal console displaying real-time packet hex traces, handshake codes, and CoreBluetooth state updates.

---

## 📂 Project Structure

```
ZeppSync/
├── screenshots/                      # Application UI screenshots
│   ├── dashboard.jpg                 # Health Dashboard & metric cards
│   ├── settings.png                  # Settings & Apple Health sync preferences
│   └── bluetooth.png                 # Bluetooth device information & controls
├── ZeppSyncApp.swift                 # Main application source code
│   ├── ZeppSyncApp                   # @main SwiftUI entry point
│   ├── HelioDirectRootView           # Root view (Sync & Settings navigation)
│   ├── RadarAnimationView            # Radar pulse BLE scanning animation
│   ├── ZeppAuthClient                # Huami/Zepp API auth & token client
│   ├── HelioKeychain                 # iOS Keychain wrapper for credentials
│   ├── HelioDirectViewModel          # BLE coordinator & observable state
│   ├── HelioLegacyParser             # Binary sensor stream parser
│   ├── HuamiTime                     # Huami packed date-time converter
│   ├── HuamiChunkedEncoder/Decoder   # Chunked framing protocol engine
│   ├── CRC32                         # IEEE 802.3 CRC-32 implementation
│   ├── AES128                        # CommonCrypto AES-ECB / AES-CBC wrappers
│   ├── HuamiECDH                     # Pure Swift sect163k1 Koblitz curve ECDH
│   ├── HealthManager                 # Apple HealthKit authorization & export
│   └── SmartHealthSyncSheet          # Interactive sync progress sheet
├── Info.plist                        # App configuration, BLE & Health permissions
├── ZeppSync.entitlements             # HealthKit entitlements
├── Assets.xcassets                   # App icons & device illustration assets
└── ZeppSync.xcodeproj                # Xcode project file
```

---

## 🛠️ Building & Setup Requirements

### Prerequisites
* **macOS:** macOS Sonoma 14.0 or newer with Xcode 15.0+ installed.
* **Target Environment:** iPhone running iOS 16.0 or later.
* **Zepp / Huami Account:** A valid account that has previously paired the wearable at least once in the official Zepp app.
* **Apple Developer Account:** Required for HealthKit entitlements and sideloading onto physical hardware.

### Setup Instructions
1. Clone the repository:
   ```bash
   git clone https://github.com/afsalrahman92/ZeppSync.git
   cd ZeppSync
   ```
2. Open the project in Xcode:
   ```bash
   open ZeppSync.xcodeproj
   ```
3. In **Signing & Capabilities**:
   * Select your personal or team Apple Developer account.
   * Ensure the **HealthKit** and **Background Modes (Bluetooth central)** capabilities are present.
4. Connect your physical iPhone and press **Run** (`⌘R`).

---

## ❓ Troubleshooting & FAQs

#### "Why did the official Zepp app log out when I logged into ZeppSync?"
> [!NOTE]
> **Don't worry! This is completely normal and only happens on the first login.**
> Zepp accounts permit one active mobile session per account at a time. When ZeppSync contacts the API to fetch your Bluetooth `auth_key`, it briefly creates a new mobile session, which logs out the official Zepp app.
> 
> **What to do:** Simply log back into the official Zepp app immediately. Because ZeppSync securely stores your `auth_key` in the iOS Keychain, ZeppSync **never needs to log into the cloud again**. It will communicate purely on-device over Bluetooth, allowing you to **use both apps simultaneously without any issues.**

#### "The app says 'Wrong auth key' during authentication"
> [!WARNING]
> If you un-pair and re-pair your ring or strap in the official Zepp app, the server will generate a **new `auth_key`**. Tap **Clear Auth** in ZeppSync Settings, log in again, and connect to sync the latest key.

#### "Device found but cannot connect / handshake hangs"
1. Make sure the official Zepp app is closed from multitasking so it does not hold an exclusive GATT lock on the BLE peripheral.
2. Verify that iOS Bluetooth is turned on and that ZeppSync has permission to access Bluetooth under **iOS Settings > ZeppSync**.

---

## 📚 Acknowledgments & References

* **[huami-token by argrento](https://codeberg.org/argrento/huami-token):** Reference implementation for the Huami / Zepp login challenge and device token extraction flow.
* **[zepp-os-esphome by kevdagoat](https://github.com/kevdagoat/zepp-os-esphome):** Invaluable reference documentation for the Zepp OS BLE characteristic UUIDs and chunked framing structures.
* **Apple Developer Documentation:** For CoreBluetooth and HealthKit framework references.

---

## 📄 License

This project is licensed under the **MIT License** — see the [LICENSE](LICENSE) file for full details.
