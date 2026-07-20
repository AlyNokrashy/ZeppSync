# HelioCore 🚀

An open-source, native iOS/macOS application built with **Swift** and **SwiftUI** designed to reverse-engineer and unlock the full potential of the **Helio Smart Device (Zepp/Huami ecosystem)**. 

**HelioCore** allows you to log in dynamically, handle the BLE handshake locally, and stream decrypted, raw health metrics in real-time without relying on proprietary cloud dashboards once authenticated.

---

## 🛠️ How it Works

1. **Dynamic Authentication:** Enter your Zepp/Huami credentials directly into the Swift app. The app securely communicates with the cloud API to fetch your unique `App Token` and `Auth Key`.
2. **Local BLE Handshake:** Leveraging iOS's native **CoreBluetooth** framework, HelioCore scans for your Helio device and performs a secure cryptographic handshake using the retrieved key.
3. **Local Data Extraction:** The app subscribes to the device's BLE characteristics, decodes the raw byte streams, and extracts recorded biometric data (such as naps) directly from the device.

---

## ✨ Features

* **Native Swift Implementation:** Fully built using Swift, SwiftUI, and CoreBluetooth for maximum performance and efficiency.
* **Automated Token Extraction:** No more hardcoded keys; log in with your account to fetch your credentials dynamically.
* **Nap Biometrics Extraction:** Parses and extracts specific health metrics recorded during naps directly from the hardware:
  * Heart Rate Variability (HRV - ms)
  * Wrist Temperature (°C)
* **Apple Health Integration:** Automatically syncs the decoded health metrics to Apple Health.
* **Privacy-First & Offline Ready:** Your credentials and biometric data are processed locally on your Apple device.

---

## 📚 Acknowledgments & References

This project was built by analyzing and adapting the cryptographic and protocol logic documented by the open-source community:

* **[huami-token by argrento](https://codeberg.org/argrento/huami-token):** Reference implementation for the Huami/Zepp API login and token extraction sequence.
* **[zepp-os-esphome by kevdagoat](https://github.com/kevdagoat/zepp-os-esphome):** Provided essential reference logic for understanding the Zepp OS BLE protocol structure and characteristic UUIDs.

---

## 🚀 Requirements

* A valid Zepp/Huami account linked to your Helio device.

---

## 🔒 Security & Privacy Note

HelioCore does not collect, log, or share your personal data. Your username, password, and biometric metrics are processed purely on-device and communicated directly to official Zepp/Huami endpoints and your local hardware.

---

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
