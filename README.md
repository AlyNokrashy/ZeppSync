# ZeppSync (HelioCore) 🚀

An open-source, native iOS application built with **Swift** and **SwiftUI** designed to unlock the full potential of the **Helio Ring, Amazfit Helio Strap, and other Zepp/Huami ecosystem devices**.

**ZeppSync** allows you to log in dynamically, handle the BLE handshake locally, and fetch decrypted, raw health metrics in real-time to sync directly with **Apple Health**, bypassing the proprietary cloud dashboards.

---

## 🛠️ How it Works

1. **Dynamic Authentication:** Enter your Zepp/Huami credentials directly into the Swift app. The app securely communicates with the cloud API to fetch your unique `App Token` and `Auth Key`. You can also configure the API server manually via the settings page.
2. **Local BLE Handshake & Scanning:** Leveraging iOS's native **CoreBluetooth** framework, ZeppSync features a built-in Bluetooth scanner with a clean, adaptive interface to discover and connect to your device locally.
3. **Local Data Extraction:** The app subscribes to the device's BLE characteristics, uses AES cryptography for the session handshake, and parses chunked byte streams to extract recorded biometric data directly from the hardware.

---

## ✨ Features

* **Native Swift Implementation:** Fully built using Swift, SwiftUI, and CoreBluetooth for maximum performance and efficiency.
* **Beautiful Adaptive UI:** Features a sleek UI design that adapts flawlessly between Light and Dark mode, including smooth native radar scanning animations.
* **Automated Token Extraction:** No more hardcoded keys; log in with your Zepp account to fetch your credentials dynamically.
* **Comprehensive Biometric Extraction:** Parses and extracts an extensive array of health metrics recorded by your device:
  * Heart Rate Variability (HRV - ms)
  * Wrist/Skin Temperature (°C/°F)
  * Resting Heart Rate (BPM)
  * Sleep Respiratory Rate
  * Blood Oxygen (SpO2 - %)
  * Steps & Activity Data
* **Apple Health Integration:** Automatically syncs the decoded health metrics directly to Apple HealthKit. You can toggle specific metrics on or off in the Settings dashboard.
* **Privacy-First & Offline Ready:** Your credentials and biometric data are processed locally on your Apple device.

---

## 📚 Acknowledgments & References

This project was built by analyzing and adapting the cryptographic and protocol logic documented by the open-source community:

* **[huami-token by argrento](https://codeberg.org/argrento/huami-token):** Reference implementation for the Huami/Zepp API login and token extraction sequence.
* **[zepp-os-esphome by kevdagoat](https://github.com/kevdagoat/zepp-os-esphome):** Provided essential reference logic for understanding the Zepp OS BLE protocol structure and characteristic UUIDs.

---

## 🚀 Requirements

* A valid Zepp/Huami account linked to your device.
* iOS 16.0+ (Tested on modern iOS environments).

---

## 🔒 Security & Privacy Note

ZeppSync does not collect, log, or share your personal data. Your username, password, and biometric metrics are processed purely on-device and communicated directly to official Zepp/Huami endpoints and your local hardware.

---

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
