import SwiftUI
import CoreBluetooth
import Foundation
import Security
import HealthKit
import Combine

@main
struct ZeppSyncApp: App {
  var body: some Scene {
    WindowGroup { HelioDirectRootView() }
  }
}

struct RadarAnimationView: View {
  var isScanning: Bool
  @Environment(\.colorScheme) var colorScheme
  @State private var isAnimating = false

  var body: some View {
    ZStack {
      if isScanning {
        Circle()
          .fill(Color.primary.opacity(0.05))
          .frame(width: 80, height: 80)
          .scaleEffect(isAnimating ? 3.0 : 1.0)
          .opacity(isAnimating ? 0.0 : 1.0)
          .animation(Animation.easeOut(duration: 1.5).repeatForever(autoreverses: false), value: isAnimating)
          
        Circle()
          .fill(Color.primary.opacity(0.05))
          .frame(width: 80, height: 80)
          .scaleEffect(isAnimating ? 2.0 : 1.0)
          .opacity(isAnimating ? 0.0 : 1.0)
          .animation(Animation.easeOut(duration: 1.5).repeatForever(autoreverses: false).delay(0.4), value: isAnimating)
      }
      
      Image(systemName: "applewatch.radiowaves.left.and.right")
        .font(.system(size: 28))
        .foregroundColor(.primary)
        .padding(16)
        .background(Circle().fill(Color.primary.opacity(0.08)))
    }
    .onChange(of: isScanning) { scanning in
      if scanning {
        isAnimating = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
          isAnimating = true
        }
      } else {
        isAnimating = false
      }
    }
    .onAppear {
      if isScanning { isAnimating = true }
    }
  }
}

// MARK: - Swift-only Amazfit Helio app

struct HelioDirectRootView: View {
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.colorScheme) private var colorScheme
  @StateObject private var vm = HelioDirectViewModel()
  @State private var zeppEmail = ""
  @State private var zeppPassword = ""
  @State private var zeppServerBase = "https://api-mifit-us3.zepp.com"
  @State private var showPassword = false
  @State private var isServerFieldEnabled = false
  @State private var selectedFetchDate = Date()
  @AppStorage("appearanceMode") private var appearanceMode = 0
  @AppStorage("isAutoSyncEnabled") private var isAutoSyncEnabled = false
  @AppStorage("isCelsius") private var isCelsius = true
  @AppStorage("syncHRV") private var syncHRV = true
  @AppStorage("syncSkinTemp") private var syncSkinTemp = true
  @AppStorage("syncSteps") private var syncSteps = false
  @AppStorage("syncSleep") private var syncSleep = false
  @AppStorage("syncSpO2") private var syncSpO2 = false
  @AppStorage("syncRespRate") private var syncRespRate = false
  @AppStorage("syncRHR") private var syncRHR = false
  @AppStorage("lastSuccessfulSync") private var lastSuccessfulSync: Double = 0
  @State private var syncRotation: Double = 0.0
  @State private var showSyncSheet = false
  @State private var sheetFetchDate = Date()
  @State private var isPushOnly = false
  @State private var showDatePicker = false
  @State private var inlineSyncProgress: CGFloat = 0.0
  @State private var isInlineSyncing = false
  @State private var inlineSyncComplete = false
  @State private var inlineSyncTimer: Timer? = nil

  var body: some View {
    TabView {
      syncTab
        .tabItem { Label("Sync", systemImage: "arrow.triangle.2.circlepath") }
      
      settingsTab
        .tabItem { Label("Settings", systemImage: "gearshape.fill") }
    }
    .preferredColorScheme(appearanceMode == 1 ? .light : (appearanceMode == 2 ? .dark : nil))
    .onChange(of: scenePhase) { phase in
      if phase == .background {
        vm.handleAppBackgrounded()
      } else if phase == .active {
        vm.handleAppForegrounded()
      }
    }
    .onAppear { vm.startFromSavedSession(autoFetchDate: selectedFetchDate) }
    .sheet(isPresented: $showSyncSheet) {
      SmartHealthSyncSheet(vm: vm, fetchDate: sheetFetchDate, isPushOnly: isPushOnly)
        .presentationDetents([.height(480)])
    }
  }

  private func deviceImageName(for name: String?) -> String {
      guard let name = name?.lowercased() else { return "helio_device" }
      
      // Match specific devices first
      if name.contains("active 3 premium") { return "active_3_premium" }
      if name.contains("active 2 round") { return "active_2_round" }
      if name.contains("active 2 square") { return "active_2_square" }
      if name.contains("active max") { return "active_max" }
      
      if name.contains("balance 3") { return "balance_3" }
      if name.contains("balance ultra") { return "balance_ultra" }
      if name.contains("balance 2") { return "balance_2" }
      
      if name.contains("cheetah 2 pro") { return "cheetah_2_pro" }
      if name.contains("cheetah 2 ultra") { return "cheetah_2_ultra" }
      
      if name.contains("t-rex 3 pro 44mm") || name.contains("trex 3 pro 44mm") { return "t_rex_3_pro_44mm" }
      if name.contains("t-rex 3 pro 48mm") || name.contains("trex 3 pro 48mm") { return "t_rex_3_pro_48mm" }
      if name.contains("t-rex 3") || name.contains("trex 3") { return "t_rex_3" }
      if name.contains("t-rex ultra 2") || name.contains("trex ultra 2") { return "t_rex_ultra_2" }
      
      if name.contains("bip 6") { return "bip_6" }
      if name.contains("bip max") { return "bip_max" }
      
      if name.contains("helio strap pro") { return "helio_strap_pro" }
      if name.contains("helio strap") { return "helio_strap" }
      if name.contains("helio ring") { return "helio_ring" }

      // General fallback if specific model isn't matched
      if name.contains("balance") { return "balance" }
      if name.contains("active") { return "active" }
      if name.contains("cheetah") { return "cheetah" }
      if name.contains("t-rex") || name.contains("trex") { return "t_rex" }
      if name.contains("bip") { return "bip" }
      if name.contains("helio") { return "helio_device" }
      
      return "helio_device" // default fallback
  }

  private var syncTab: some View {
    NavigationStack {
      ZStack {
        (colorScheme == .light ? Color(uiColor: .secondarySystemBackground) : Color(uiColor: .systemGray6)).ignoresSafeArea()
        
        ScrollView {
          VStack(spacing: 24) {
            // Header
            HStack {
              VStack(alignment: .leading, spacing: 4) {
                Text(greetingText)
                  .font(.subheadline)
                  .foregroundColor(.gray)
                Button {
                  showDatePicker = true
                } label: {
                  HStack(spacing: 6) {
                    Text(formatHeaderDate(selectedFetchDate))
                      .font(.title2)
                      .fontWeight(.semibold)
                      .foregroundColor(.primary)
                    Image(systemName: "chevron.down")
                      .font(.headline)
                      .foregroundColor(.primary)
                  }
                }
              }
              Spacer()
              HStack(spacing: 12) {
                  NavigationLink {
                      ScrollView { connectionCard.padding() }
                          .background(Color(uiColor: .systemGray6))
                          .navigationTitle("Bluetooth")
                  } label: {
                      ZStack {
                          Circle()
                              .fill(colorScheme == .light ? Color(uiColor: .systemBackground) : Color(uiColor: .systemGray5))
                              .shadow(color: colorScheme == .light ? Color.black.opacity(0.05) : Color.clear, radius: 4, x: 0, y: 2)
                              .overlay(Circle().stroke(colorScheme == .dark ? Color.white.opacity(0.1) : Color.clear, lineWidth: 1))
                              .frame(width: 48, height: 48)
                          Image(systemName: "dot.radiowaves.left.and.right")
                              .font(.title2)
                              .foregroundColor(.blue)
                      }
                  }
                  NavigationLink {
                      ScrollView { authKeyCard.padding() }
                          .background(Color(uiColor: .systemGray6))
                          .navigationTitle("Zepp Login")
                  } label: {
                      ZStack {
                          Circle()
                              .fill(colorScheme == .light ? Color(uiColor: .systemBackground) : Color(uiColor: .systemGray5))
                              .shadow(color: colorScheme == .light ? Color.black.opacity(0.05) : Color.clear, radius: 4, x: 0, y: 2)
                              .overlay(Circle().stroke(colorScheme == .dark ? Color.white.opacity(0.1) : Color.clear, lineWidth: 1))
                              .frame(width: 48, height: 48)
                          Image(systemName: "person.fill")
                              .font(.title2)
                              .foregroundColor(.gray)
                      }
                  }
              }
            }
            .padding(.horizontal)
            .padding(.top, 16)
            
            // Connected Devices
            VStack(alignment: .leading, spacing: 12) {
              Text("Connected Devices")
                .font(.headline)
                .foregroundColor(.primary)
                .padding(.horizontal)
              
              if let deviceName = vm.connectedDeviceName {
                  VStack(spacing: 0) {
                      // Helio Device Card
                      HStack {
                          VStack(alignment: .leading, spacing: 8) {
                              if let battery = vm.batteryLevel {
                                  Text(deviceName)
                                  .font(.headline)
                                  .foregroundColor(.primary)
                                  .lineLimit(2)
                                  .fixedSize(horizontal: false, vertical: true)
                                  
                              HStack(alignment: .firstTextBaseline, spacing: 2) {
                                  Text("\(battery)")
                                      .font(.system(size: 40, weight: .bold))
                                  Text("%")
                                      .font(.title3)
                                      .foregroundColor(.gray)
                              }
                              
                              if isInlineSyncing {
                                  VStack(alignment: .leading, spacing: 4) {
                                      Text("Syncing to Apple Health...")
                                          .font(.caption2)
                                          .foregroundColor(.green)
                                      GeometryReader { geometry in
                                          ZStack(alignment: .leading) {
                                              Capsule().fill(Color.gray.opacity(0.3)).frame(height: 8)
                                              Capsule().fill(Color.green)
                                                  .frame(width: geometry.size.width * inlineSyncProgress, height: 8)
                                          }
                                      }.frame(width: 150, height: 8)
                                  }
                                  .padding(.top, 4).padding(.trailing, 20)
                              } else if inlineSyncComplete {
                                  Text("Sync Complete")
                                      .font(.subheadline.bold())
                                      .foregroundColor(.green)
                                      .padding(.top, 4)
                              } else {
                                  GeometryReader { geometry in
                                      ZStack(alignment: .leading) {
                                          Capsule()
                                              .fill(Color.gray.opacity(0.3))
                                              .frame(height: 8)
                                          Capsule()
                                              .fill(Color.green)
                                              .frame(width: geometry.size.width * CGFloat(battery) / 100, height: 8)
                                      }
                                  }
                                  .frame(width: 150, height: 8)
                                  .padding(.top, 4)
                                  .padding(.trailing, 20)
                              }
                          } else {
                              Text(deviceName)
                                  .font(.headline)
                                  .foregroundColor(.primary)
                                  .lineLimit(2)
                                  .fixedSize(horizontal: false, vertical: true)
                                  
                              HStack(alignment: .firstTextBaseline, spacing: 2) {
                                  Text("--")
                                      .font(.system(size: 40, weight: .bold))
                                  Text("%")
                                      .font(.title3)
                                      .foregroundColor(.gray)
                              }
                              
                              if isInlineSyncing {
                                  VStack(alignment: .leading, spacing: 4) {
                                      Text("Syncing to Apple Health...")
                                          .font(.caption2)
                                          .foregroundColor(.green)
                                      GeometryReader { geometry in
                                          ZStack(alignment: .leading) {
                                              Capsule().fill(Color.gray.opacity(0.3)).frame(height: 8)
                                              Capsule().fill(Color.green)
                                                  .frame(width: geometry.size.width * inlineSyncProgress, height: 8)
                                          }
                                      }.frame(width: 150, height: 8)
                                  }
                                  .padding(.top, 4).padding(.trailing, 20)
                              } else if inlineSyncComplete {
                                  Text("Sync Complete")
                                      .font(.subheadline.bold())
                                      .foregroundColor(.green)
                                      .padding(.top, 4)
                              } else {
                                  GeometryReader { geometry in
                                      Capsule()
                                          .fill(Color.gray.opacity(0.3))
                                          .frame(height: 8)
                                  }
                                  .frame(width: 150, height: 8)
                                  .padding(.top, 4)
                                  .padding(.trailing, 20)
                              }
                          }
                      }
                      
                      Spacer()
                      
                      Image(deviceImageName(for: deviceName))
                          .resizable()
                          .scaledToFit()
                          .frame(width: 140, height: 140)
                          .scaleEffect(1.4)
                          .offset(x: -20)
                  }
                  .padding(.top, 24)
                  .padding(.bottom, 16)
                  .padding(.leading, 24)
                  
                  // Sync to Apple Health
                  Button {
                      if isInlineSyncing { return }
                      isInlineSyncing = true
                      inlineSyncProgress = 0.0
                      inlineSyncComplete = false
                      
                      inlineSyncTimer?.invalidate()
                      inlineSyncTimer = Timer.scheduledTimer(withTimeInterval: 0.02, repeats: true) { timer in
                          if inlineSyncProgress < 1.0 {
                              inlineSyncProgress += 0.02
                          } else {
                              timer.invalidate()
                              inlineSyncComplete = true
                              isInlineSyncing = false
                              vm.pushToAppleHealth()
                              
                              DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                                  withAnimation {
                                      inlineSyncComplete = false
                                  }
                              }
                          }
                      }
                  } label: {
                      HStack(spacing: 12) {
                          Text("Sync to Apple Health")
                          Image(systemName: "arrow.triangle.2.circlepath")
                      }
                      .font(.headline.bold())
                      .frame(maxWidth: .infinity)
                      .padding(.vertical, 14)
                      .background(
                          Capsule()
                              .fill(Color.green.gradient)
                              .shadow(color: .green.opacity(0.3), radius: 6, x: 0, y: 3)
                      )
                      .foregroundColor(.white)
                  }
                  .padding(.horizontal, 24)
                  .padding(.bottom, 8)
                  
                  let syncText: String = {
                      if lastSuccessfulSync > 0 {
                          return Date(timeIntervalSince1970: lastSuccessfulSync).formatted(date: .abbreviated, time: .shortened)
                      } else {
                          return "Never"
                      }
                  }()
                  Text("Last synced: \(syncText)")
                      .font(.caption)
                      .foregroundStyle(.secondary)
                      .padding(.top, 8)
                      .padding(.bottom, 24)
              }
              .cardBackground()
              .padding(.horizontal)
              } else {
                  VStack(spacing: 12) {
                      Image(systemName: "link")
                          .font(.largeTitle)
                          .foregroundColor(.gray)
                      Text("No Device Connected")
                          .font(.headline)
                          .foregroundColor(.gray)
                      Text("Go to Bluetooth settings to connect your Helio device.")
                          .font(.subheadline)
                          .foregroundColor(.gray)
                          .multilineTextAlignment(.center)
                  }
                  .frame(maxWidth: .infinity)
                  .padding(.vertical, 32)
                  .padding(.horizontal, 24)
                  .background(Color(uiColor: .systemGray5))
                  .clipShape(RoundedRectangle(cornerRadius: 12))
                  .padding(.horizontal)
              }
            }
            
            // Health Dashboard
            VStack(alignment: .leading, spacing: 12) {
                Text("Health Dashboard")
                    .font(.headline)
                    .foregroundColor(.primary)
                    .padding(.horizontal)
                    
                VStack(spacing: 12) {
                    HealthMetricCard(title: "RESPIRATORY RATE", icon: "lungs.fill", value: vm.fetchedRespRateText == "--" ? "--" : vm.fetchedRespRateText, unit: "rpm")
                    HealthMetricCard(title: "RESTING HEART RATE", icon: "heart.fill", value: vm.fetchedRHRText == "--" ? "--" : vm.fetchedRHRText, unit: "bpm")
                    HealthMetricCard(title: "HEART RATE VARIABILITY", icon: "waveform.path.ecg", value: vm.fetchedHRVText == "--" ? "--" : vm.fetchedHRVText, unit: "ms")
                    HealthMetricCard(title: "BLOOD OXYGEN", icon: "drop.fill", value: vm.fetchedSpo2Text == "--" ? "--" : vm.fetchedSpo2Text, unit: "%")
                    let tempValStr: String = {
                        if vm.fetchedTempText == "--" { return "--" }
                        if let tempC = Double(vm.fetchedTempText) {
                            if isCelsius {
                                return String(format: "%.1f", tempC)
                            } else {
                                return String(format: "%.1f", (tempC * 9/5) + 32)
                            }
                        }
                        return vm.fetchedTempText
                    }()
                    HealthMetricCard(title: "SKIN TEMPERATURE", icon: "thermometer", value: tempValStr, unit: isCelsius ? "°C" : "°F")
                    HealthMetricCard(title: "STEPS", icon: "figure.walk", value: vm.fetchedStepsText == "0" ? "--" : vm.fetchedStepsText, unit: "steps")
                }
                .padding(.horizontal)
            }
            
            Spacer()
          }
        }
      }
      .navigationBarHidden(true)
      .refreshable {
          if vm.connectedDeviceName != nil {
              vm.sync(date: selectedFetchDate, autoSyncToHealthKit: false)
              // Wait for sync to finish to dismiss the spinner. Since vm.sync is async via Combine/GCD, 
              // we can simply sleep for a reasonable amount of time or poll until isFetching is false.
              // A simple 2 second delay gives the UI time to show the fetch starting.
              try? await Task.sleep(nanoseconds: 2_000_000_000)
              while vm.isFetchingZeppToken || vm.status.contains("سحب") || vm.status.contains("الاتصال") || vm.status.contains("Fetching") {
                  try? await Task.sleep(nanoseconds: 500_000_000)
              }
          }
      }
      .onChange(of: selectedFetchDate) { _ in
          if vm.connectedDeviceName != nil {
              vm.sync(date: selectedFetchDate, autoSyncToHealthKit: false)
          }
      }
      .sheet(isPresented: $showDatePicker) {
          VStack {
              DatePicker("Select Date", selection: $selectedFetchDate, in: ...Date(), displayedComponents: .date)
                  .datePickerStyle(.graphical)
                  .padding()
              Button("Done") {
                  showDatePicker = false
              }
              .font(.headline)
              .padding()
          }
          .presentationDetents([.medium])
      }
    }
  }

  private func formatHeaderDate(_ date: Date) -> String {
      let calendar = Calendar.current
      if calendar.isDateInToday(date) {
          let formatter = DateFormatter()
          formatter.dateFormat = "MMMM d"
          return "Today, \(formatter.string(from: date))"
      } else {
          let formatter = DateFormatter()
          formatter.dateFormat = "EEEE, MMMM d"
          return formatter.string(from: date)
      }
  }

  private var greetingText: String {
      let hour = Calendar.current.component(.hour, from: Date())
      if hour < 12 { return "Good morning" }
      if hour < 17 { return "Good afternoon" }
      return "Good evening"
  }

  private func batteryIcon(for level: Int) -> String {
      switch level {
      case 0...10: return "battery.0"
      case 11...35: return "battery.25"
      case 36...65: return "battery.50"
      case 66...85: return "battery.75"
      default: return "battery.100"
      }
  }

  private func statusRow(title: String, subtitle: String, icon: String, isGood: Bool) -> some View {
    HStack {
      Image(systemName: icon)
        .font(.title2)
        .foregroundColor(isGood ? .green : .gray)
        .frame(width: 40)
      VStack(alignment: .leading) {
        Text(title).font(.headline)
        Text(subtitle).font(.caption).foregroundColor(.secondary).lineLimit(1)
      }
      Spacer()
      Image(systemName: isGood ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
        .foregroundColor(isGood ? .green : .orange)
    }
    .padding()
    .cardBackground()
  }

  // Data tab removed to streamline Bluetooth bandwidth.

  private var settingsTab: some View {
    NavigationStack {
      List {
        Section(header: Text("Basic Settings")) {
          HStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 8).fill(Color.purple.opacity(0.8))
              .frame(width: 32, height: 32)
              .overlay(Image(systemName: appearanceMode == 1 ? "sun.max.fill" : (appearanceMode == 2 ? "moon.fill" : "circle.lefthalf.filled")).foregroundColor(.white))
            Picker("Appearance", selection: $appearanceMode) {
                Text("System").tag(0)
                Text("Light").tag(1)
                Text("Dark").tag(2)
            }
          }
          HStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 8).fill(Color.cyan.opacity(0.8))
              .frame(width: 32, height: 32)
              .overlay(Image(systemName: "thermometer").foregroundColor(.white))
            Picker("Temperature Unit", selection: $isCelsius) {
                Text("°C").tag(true)
                Text("°F").tag(false)
            }
          }
          Toggle(isOn: $isAutoSyncEnabled) {
            HStack(spacing: 16) {
              RoundedRectangle(cornerRadius: 8).fill(Color.orange.opacity(0.8))
                .frame(width: 32, height: 32)
                .overlay(Image(systemName: "arrow.triangle.2.circlepath").foregroundColor(.white))
              Text("Auto Sync")
            }
          }
        }
        .listRowBackground(colorScheme == .light ? Color(uiColor: .systemBackground) : Color(uiColor: .systemGray5))
        
        Section(header: Text("Apple Health Sync")) {
          NavigationLink {
            Form {
              Toggle("Heart Rate Variability", isOn: $syncHRV)
              Toggle("Skin Temperature", isOn: $syncSkinTemp)
              Toggle("Steps", isOn: $syncSteps)
              Toggle("Sleep", isOn: $syncSleep)
              Toggle("Blood Oxygen (SpO2)", isOn: $syncSpO2)
              Toggle("Respiratory Rate", isOn: $syncRespRate)
              Toggle("Resting Heart Rate", isOn: $syncRHR)
            }
            .navigationTitle("Sync Preferences")
          } label: {
            HStack(spacing: 16) {
              RoundedRectangle(cornerRadius: 8).fill(Color.pink.opacity(0.8))
                .frame(width: 32, height: 32)
                .overlay(Image(systemName: "heart.text.square.fill").foregroundColor(.white))
              Text("Sync Preferences")
            }
          }
        }
        .listRowBackground(colorScheme == .light ? Color(uiColor: .systemBackground) : Color(uiColor: .systemGray5))
        
        Section(header: Text("Account & Device")) {
          NavigationLink {
            ScrollView { authKeyCard.padding() }
              .background(colorScheme == .light ? Color(uiColor: .secondarySystemBackground) : Color(uiColor: .systemGray6))
              .navigationTitle("Zepp Login")
          } label: {
            HStack(spacing: 16) {
              RoundedRectangle(cornerRadius: 8).fill(Color.teal.opacity(0.8))
                .frame(width: 32, height: 32)
                .overlay(Image(systemName: "person.crop.circle.fill").foregroundColor(.white))
              Text("Zepp Login")
            }
          }
          NavigationLink {
            ScrollView { connectionCard.padding() }
              .background(colorScheme == .light ? Color(uiColor: .secondarySystemBackground) : Color(uiColor: .systemGray6))
              .navigationTitle("Bluetooth")
          } label: {
            HStack(spacing: 16) {
              RoundedRectangle(cornerRadius: 8).fill(Color.blue.opacity(0.8))
                .frame(width: 32, height: 32)
                .overlay(Image(systemName: "dot.radiowaves.left.and.right").foregroundColor(.white))
              Text("Bluetooth Connection")
            }
          }
        }
        .listRowBackground(colorScheme == .light ? Color(uiColor: .systemBackground) : Color(uiColor: .systemGray5))
        
        Section(header: Text("Advanced Settings")) {
          NavigationLink {
            ScrollView { logCard.padding() }
              .background(colorScheme == .light ? Color(uiColor: .secondarySystemBackground) : Color(uiColor: .systemGray6))
              .navigationTitle("Terminal Log")
          } label: {
            HStack(spacing: 16) {
              RoundedRectangle(cornerRadius: 8).fill(Color.gray.opacity(0.8))
                .frame(width: 32, height: 32)
                .overlay(Image(systemName: "terminal.fill").foregroundColor(.white))
              Text("Terminal Log")
            }
          }
        }
        .listRowBackground(colorScheme == .light ? Color(uiColor: .systemBackground) : Color(uiColor: .systemGray5))
        
        let versionStr = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let buildStr = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        Text("Version \(versionStr) (\(buildStr))")
          .font(.footnote)
          .foregroundColor(.secondary)
          .frame(maxWidth: .infinity, alignment: .center)
          .listRowBackground(Color.clear)
      }
      .scrollContentBackground(.hidden)
      .background(colorScheme == .light ? Color(uiColor: .secondarySystemBackground) : Color(uiColor: .systemGray6))
      .navigationTitle("Settings")
    }
  }
  private var authKeyCard: some View {
    VStack(alignment: .leading, spacing: 12) {
      if vm.authKeyHex.isEmpty {
        VStack(alignment: .leading, spacing: 8) {
          Text("Email Address")
            .font(.subheadline)
            .fontWeight(.medium)
            .foregroundColor(.secondary)
          
          HStack {
            Image(systemName: "person")
              .foregroundColor(.secondary)
            TextField("Enter your zepp email", text: $zeppEmail)
              .textInputAutocapitalization(.never)
              .keyboardType(.emailAddress)
              .autocorrectionDisabled()
              .textContentType(.username)
          }
          .padding(14)
          .background(Color(uiColor: .systemGray6), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }

        VStack(alignment: .leading, spacing: 8) {
          Text("Password")
            .font(.subheadline)
            .fontWeight(.medium)
            .foregroundColor(.secondary)
          
          HStack {
            Image(systemName: "lock")
              .foregroundColor(.secondary)
            if showPassword {
              TextField("Enter your zepp password", text: $zeppPassword)
                .textContentType(.password)
            } else {
              SecureField("Enter your zepp password", text: $zeppPassword)
                .textContentType(.password)
            }
            Button(action: { showPassword.toggle() }) {
              Image(systemName: showPassword ? "eye.slash" : "eye")
                .foregroundColor(.secondary)
            }
          }
          .padding(14)
          .background(Color(uiColor: .systemGray6), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }

        VStack(alignment: .leading, spacing: 8) {
          Text("API Server")
            .font(.subheadline)
            .fontWeight(.medium)
            .foregroundColor(.secondary)
          
          HStack {
            Image(systemName: "network")
              .foregroundColor(.secondary)
            TextField("Server URL", text: $zeppServerBase)
              .textInputAutocapitalization(.never)
              .keyboardType(.URL)
              .autocorrectionDisabled()
              .disabled(!isServerFieldEnabled)
              .foregroundColor(isServerFieldEnabled ? .primary : .secondary)
            
            Button(action: { isServerFieldEnabled.toggle() }) {
              Image(systemName: isServerFieldEnabled ? "lock.open.fill" : "lock.fill")
                .foregroundColor(isServerFieldEnabled ? .primary : .secondary)
            }
          }
          .padding(14)
          .background(Color(uiColor: .systemGray6), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }

        Button {
          vm.loginAndFetchAuthKey(email: zeppEmail, password: zeppPassword, serverBase: zeppServerBase)
        } label: {
          Text(vm.isFetchingZeppToken ? "Logging in…" : "Login")
            .font(.headline)
            .foregroundColor(colorScheme == .light ? .white : .black)
            .frame(maxWidth: .infinity)
            .padding(16)
            .background(colorScheme == .light ? Color.black : Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(.vertical, 8)
        .disabled(vm.isFetchingZeppToken || zeppEmail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || zeppPassword.isEmpty)
        
        VStack(spacing: 4) {
          Text("Log in to fetch your auth key automatically.")
            .font(.caption)
            .foregroundStyle(.secondary)
          Text("Note: Signing into Zepp here will force-logout the official Zepp app on your phone.")
            .font(.caption)
            .foregroundColor(.orange)
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, alignment: .center)
      } else {
        HStack(spacing: 8) {
          Image(systemName: "checkmark.seal.fill").foregroundStyle(.green)
          Text("Auth key saved")
            .font(.subheadline.bold())
          Spacer()
          Button("Clear Auth") { vm.clearStoredAuthKey() }
            .font(.caption)
            .buttonStyle(.bordered)
          Button("Reset Sync") { HealthManager.shared.resetSyncState() }
            .font(.caption)
            .buttonStyle(.bordered)
        }
      }
    }
    .padding(16)
    .cardBackground()
  }

  private var connectionCard: some View {
    VStack(alignment: .leading, spacing: 16) {
      if !vm.isBluetoothPoweredOn {
        VStack(spacing: 24) {
          Image(systemName: "antenna.radiowaves.left.and.right")
            .font(.system(size: 40))
            .foregroundColor(.white)
            .padding(20)
            .background(Circle().fill(Color.blue))
            .padding(.top, 20)
          
          Text("Turn on Bluetooth")
            .font(.title2.bold())
          
          Text("Turn Bluetooth on from your device if you haven't already to pair it with your sensor.")
            .font(.body)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal)
            
          Button {
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
          } label: {
            Text("Open Settings")
              .font(.headline)
              .foregroundColor(.white)
              .frame(maxWidth: .infinity)
              .padding()
              .background(Color.blue, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
          }
          .padding(.top, 16)
        }
        .frame(maxWidth: .infinity)
      } else {
        if let connectedName = vm.connectedDeviceName {
          Text("Connected Device").font(.subheadline).foregroundStyle(.secondary)
          HStack(spacing: 16) {
            ZStack {
              Circle().fill(Color.green).frame(width: 48, height: 48)
              Image(systemName: "applewatch").foregroundStyle(.black).font(.title2)
            }
            VStack(alignment: .leading, spacing: 4) {
              Text(connectedName).font(.body.bold())
              if let bat = vm.batteryLevel {
                HStack(spacing: 4) {
                  Text("\(bat)%").font(.subheadline).foregroundStyle(.secondary)
                  Image(systemName: "battery.100").foregroundStyle(.green)
                }
              }
            }
            Spacer()
            Menu {
              Button(action: {
                // Rename action (placeholder for future implementation)
              }) {
                Label("Rename", systemImage: "pencil")
              }
              Button(role: .destructive, action: {
                vm.disconnect()
              }) {
                Label("Disconnect", systemImage: "xmark.circle")
              }
            } label: {
              Image(systemName: "ellipsis")
                .font(.title3)
                .foregroundColor(.secondary)
                .padding(8)
                .background(Color(uiColor: .systemGray6), in: Circle())
            }
          }
          .padding(.vertical, 8)
          
          Divider().padding(.vertical, 8)
        }

        VStack(spacing: 12) {
          RadarAnimationView(isScanning: vm.isScanning)
            
          Text(vm.isScanning ? "Searching for devices..." : "Ready to pair")
            .font(.headline)
            
          Text("Make sure your sensor is unlocked and its Bluetooth is enabled")
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            
          if !vm.isScanning {
            Button {
              vm.scan()
            } label: {
              Text("Scan for devices")
                .font(.subheadline.bold())
                .foregroundColor(colorScheme == .light ? .white : .black)
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                .background(colorScheme == .light ? Color.black : Color.white, in: Capsule())
            }
            .padding(.top, 8)
          } else {
            ProgressView().padding(.top, 8)
          }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        
        let discovered = vm.devices.filter { $0.name != vm.connectedDeviceName }
        if !discovered.isEmpty {
          Text("History").font(.subheadline).foregroundStyle(.secondary).padding(.top, 16)
          
          VStack(spacing: 12) {
            ForEach(discovered) { device in
              Button {
                vm.connect(to: device)
              } label: {
                HStack(spacing: 16) {
                  Image(systemName: "applewatch")
                    .font(.title2)
                    .foregroundColor(.primary)
                  
                  Text(device.name)
                    .font(.body.weight(.medium))
                    .foregroundColor(.primary)
                  
                  Spacer()
                }
                .padding(16)
                .background(Color(uiColor: .systemGray6), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
              }
            }
          }
        }
      }
    }
    .padding(16)
    .cardBackground()
  }




  private var logCard: some View {
    VStack(alignment: .leading, spacing: 8) {
      Label("Terminal Log", systemImage: "terminal").font(.headline)
      ScrollView {
        Text(vm.logLines.suffix(80).joined(separator: "\n"))
          .font(.caption2.monospaced())
          .frame(maxWidth: .infinity, alignment: .leading)
      }
      .frame(minHeight: 120, maxHeight: 260)
      .padding(10)
      .background(Color(uiColor: .systemGray5), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
    .padding(16)
    .cardBackground()
  }
}

private struct DataCategoryCard: View {
  let title: String; let value: String; let unit: String
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text(title).font(.subheadline).foregroundStyle(.secondary)
        Spacer()
        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
      }
      Spacer()
      HStack(alignment: .firstTextBaseline, spacing: 4) {
        Text(value).font(.system(size: 28, weight: .bold, design: .rounded))
        Text(unit).font(.caption).foregroundStyle(.secondary).fontWeight(.bold)
      }
    }
    .padding(16)
    .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
    .cardBackground()
  }
}

struct AdaptiveCardBackgroundModifier: ViewModifier {
    @Environment(\.colorScheme) var colorScheme
    
    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(colorScheme == .light ? Color(uiColor: .systemBackground) : Color(uiColor: .systemGray5))
                    .shadow(color: colorScheme == .light ? Color.black.opacity(0.06) : Color.clear, radius: 8, x: 0, y: 4)
            )
    }
}

private extension View {
  func cardBackground() -> some View {
    self.modifier(AdaptiveCardBackgroundModifier())
  }
}


// MARK: - Zepp token fetcher (Swift port of huami-token Amazfit flow)

struct ZeppFetchedAuthKey {
  let mac: String
  let active: Bool
  let authKeyHex: String
}

enum ZeppAuthError: LocalizedError {
  case invalidServer
  case badHTTP(String)
  case missingRedirect
  case missingTokens
  case invalidJSON(String)
  case noDevices
  case noAuthKey

  var errorDescription: String? {
    switch self {
    case .invalidServer: return "Invalid Zepp API server URL"
    case .badHTTP(let message): return message
    case .missingRedirect: return "Zepp did not return the expected login redirect"
    case .missingTokens: return "Zepp login redirect did not include access/refresh tokens"
    case .invalidJSON(let message): return message
    case .noDevices: return "No linked Zepp devices found. Pair and sync the watch in Zepp first."
    case .noAuthKey: return "Linked device did not include auth_key. Re-sync it in Zepp, then try again."
    }
  }
}

private final class ZeppNoRedirectDelegate: NSObject, URLSessionTaskDelegate {
  func urlSession(
    _ session: URLSession,
    task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse,
    newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void
  ) {
    completionHandler(nil)
  }
}

struct ZeppAuthClient {
  let serverBase: String

  private let tokensURL = URL(string: "https://api-user-us2.zepp.com/v2/registrations/tokens")!
  private let encryptionKey = Data("xeNtBVqzDc6tuNTh".utf8)
  private let encryptionIV = Data("MAAAYAAAAAAAAABg".utf8)

  func fetchBluetoothAuthKey(email: String, password: String) async throws -> ZeppFetchedAuthKey {
    let accessToken = try await getAccessToken(email: email, password: password)
    let login = try await login(accessToken: accessToken)
    defer { Task { try? await logout(loginToken: login.loginToken) } }
    let devices = try await getDevices(userID: login.userID, appToken: login.appToken)
    guard !devices.isEmpty else { throw ZeppAuthError.noDevices }
    let selected = devices.first(where: { $0.active }) ?? devices[0]
    let key = selected.authKeyHex.replacingOccurrences(of: "0x", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
    guard Data(hex: key)?.count == 16 else { throw ZeppAuthError.noAuthKey }
    return ZeppFetchedAuthKey(mac: selected.mac, active: selected.active, authKeyHex: key.lowercased())
  }

  private func getAccessToken(email: String, password: String) async throws -> String {
    var payload: [String: String] = [
      "emailOrPhone": email,
      "state": "REDIRECTION",
      "client_id": "HuaMi",
      "password": password,
      "redirect_uri": "https://s3-us-west-2.amazonaws.com/hm-registration/successsignin.html",
      "region": "us-west-2",
      "country_code": "US"
    ]
    let encoded = formURLEncoded(payload, repeating: ["token": ["access", "refresh"]])
    let encrypted = try AES128.cbcEncryptPKCS7(key: encryptionKey, iv: encryptionIV, data: Data(encoded.utf8))
    var request = URLRequest(url: tokensURL)
    request.httpMethod = "POST"
    request.httpBody = encrypted
    request.allHTTPHeaderFields = zeppTokenHeaders
    let delegate = ZeppNoRedirectDelegate()
    let session = URLSession(configuration: .ephemeral, delegate: delegate, delegateQueue: nil)
    let (_, response) = try await session.data(for: request)
    guard let http = response as? HTTPURLResponse else { throw ZeppAuthError.badHTTP("No HTTP response from Zepp token endpoint") }
    guard http.statusCode == 303 else { throw ZeppAuthError.badHTTP("Zepp token endpoint returned HTTP \(http.statusCode)") }
    guard let location = http.value(forHTTPHeaderField: "Location"), let components = URLComponents(string: location) else { throw ZeppAuthError.missingRedirect }
    let query = Dictionary(grouping: components.queryItems ?? [], by: { $0.name }).mapValues { $0.first?.value ?? "" }
    guard let access = query["access"], !access.isEmpty, let refresh = query["refresh"], !refresh.isEmpty else { throw ZeppAuthError.missingTokens }
    return access
  }

  private func login(accessToken: String) async throws -> (loginToken: String, appToken: String, userID: String) {
    var payload: [String: String] = [
      "code": accessToken,
      "device_id": UUID().uuidString,
      "device_model": "android_phone",
      "app_version": "9.12.5",
      "dn": "api-mifit.zepp.com,api-user.zepp.com,api-mifit.zepp.com,api-watch.zepp.com,app-analytics.zepp.com,auth.zepp.com,api-analytics.zepp.com",
      "third_name": "huami",
      "source": "com.huami.watch.hmwatchmanager:9.12.5:151689",
      "app_name": "com.huami.midong",
      "country_code": "US",
      "grant_type": "access_token",
      "allow_registration": "false",
      "lang": "en",
      "countryState": "US-NY"
    ]
    let url = try serverURL(path: "/v2/client/login")
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.httpBody = Data(formURLEncoded(payload).utf8)
    request.allHTTPHeaderFields = zeppLoginHeaders
    let (data, response) = try await URLSession.shared.data(for: request)
    try requireOK(response, endpoint: "login")
    guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
          let tokenInfo = root["token_info"] as? [String: Any],
          let loginToken = tokenInfo["login_token"] as? String,
          let appToken = tokenInfo["app_token"] as? String,
          let userID = tokenInfo["user_id"] as? String else {
      throw ZeppAuthError.invalidJSON("Zepp login response did not include token_info")
    }
    return (loginToken, appToken, userID)
  }

  private func getDevices(userID: String, appToken: String) async throws -> [ZeppDeviceToken] {
    var components = URLComponents(url: try serverURL(path: "/users/\(userID)/devices"), resolvingAgainstBaseURL: false)!
    let r1 = UUID().uuidString
    let r2 = UUID().uuidString
    components.queryItems = [
      URLQueryItem(name: "r", value: r1),
      URLQueryItem(name: "r", value: r2),
      URLQueryItem(name: "enableMultiDeviceOnMultiType", value: "true"),
      URLQueryItem(name: "enableMultiDeviceOnMultiType", value: "true"),
      URLQueryItem(name: "userid", value: userID),
      URLQueryItem(name: "appid", value: String(UInt64.random(in: 1...UInt64.max))),
      URLQueryItem(name: "channel", value: "a100900101016"),
      URLQueryItem(name: "country", value: "US"),
      URLQueryItem(name: "cv", value: "151689_9.12.5"),
      URLQueryItem(name: "device", value: "android_32"),
      URLQueryItem(name: "device_type", value: "android_phone"),
      URLQueryItem(name: "enableMultiDevice", value: "true"),
      URLQueryItem(name: "lang", value: "en_US"),
      URLQueryItem(name: "timezone", value: TimeZone.current.identifier),
      URLQueryItem(name: "v", value: "2.0")
    ]
    var request = URLRequest(url: components.url!)
    var headers = zeppDeviceHeaders(appToken: appToken)
    headers["x-request-id"] = UUID().uuidString
    request.allHTTPHeaderFields = headers
    let (data, response) = try await URLSession.shared.data(for: request)
    try requireOK(response, endpoint: "devices")
    guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw ZeppAuthError.invalidJSON("Device response is not JSON") }
    let rawItems = root["items"] as? [[String: Any]] ?? []
    return rawItems.compactMap(ZeppDeviceToken.init(apiItem:))
  }

  private func logout(loginToken: String) async throws {
    let url = try serverURL(path: "/v1/client/logout")
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.httpBody = Data(formURLEncoded(["login_token": loginToken, "os_verison": "vnull"]).utf8)
    request.allHTTPHeaderFields = zeppLogoutHeaders
    _ = try? await URLSession.shared.data(for: request)
  }

  private func serverURL(path: String) throws -> URL {
    let cleaned = serverBase.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    guard let url = URL(string: cleaned + path) else { throw ZeppAuthError.invalidServer }
    return url
  }

  private func requireOK(_ response: URLResponse, endpoint: String) throws {
    guard let http = response as? HTTPURLResponse else { throw ZeppAuthError.badHTTP("No HTTP response from Zepp \(endpoint)") }
    guard (200..<300).contains(http.statusCode) else { throw ZeppAuthError.badHTTP("Zepp \(endpoint) returned HTTP \(http.statusCode)") }
  }
}

private struct ZeppDeviceToken {
  let mac: String
  let active: Bool
  let authKeyHex: String

  init?(apiItem: [String: Any]) {
    mac = apiItem["macAddress"] as? String ?? "??:??:??:??:??:??"
    active = (apiItem["activeStatus"] as? Int ?? 0) != 0
    let additionalInfoString = apiItem["additionalInfo"] as? String ?? "{}"
    guard let data = additionalInfoString.data(using: .utf8),
          let info = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let key = info["auth_key"] as? String,
          !key.isEmpty, key != "??" else { return nil }
    authKeyHex = key
  }
}

private func formURLEncoded(_ values: [String: String], repeating: [String: [String]] = [:]) -> String {
  var parts: [String] = []
  for key in values.keys.sorted() {
    if let value = values[key] { parts.append("\(urlEscape(key))=\(urlEscape(value))") }
  }
  for key in repeating.keys.sorted() {
    for value in repeating[key] ?? [] { parts.append("\(urlEscape(key))=\(urlEscape(value))") }
  }
  return parts.joined(separator: "&")
}

private func urlEscape(_ value: String) -> String {
  var allowed = CharacterSet.urlQueryAllowed
  allowed.remove(charactersIn: ":#[]@!$&'()*+,;=")
  return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
}

private let zeppTokenHeaders: [String: String] = [
  "app_name": "com.huami.midong",
  "appname": "com.huami.midong",
  "cv": "151689_9.12.5",
  "v": "2.0",
  "appplatform": "android_phone",
  "vb": "202509151347",
  "vn": "9.12.5",
  "user-agent": "Zepp/9.12.5 (Pixel 4; Android 12; Density/2.75)",
  "x-hm-ekv": "1",
  "content-type": "application/x-www-form-urlencoded; charset=UTF-8",
  "accept-encoding": "gzip"
]

private let zeppLoginHeaders: [String: String] = [
  "app_name": "com.huami.webapp",
  "appname": "com.huami.webapp",
  "origin": "https://user.zepp.com",
  "referer": "https://user.zepp.com/",
  "user-agent": "Mozilla/5.0 (X11; Linux x86_64; rv:133.0) Gecko/20100101 Firefox/133.0",
  "content-type": "application/x-www-form-urlencoded; charset=UTF-8",
  "accept": "application/json, text/plain, */*",
  "accept-language": "en-US,en;q=0.5"
]

private func zeppDeviceHeaders(appToken: String) -> [String: String] {
  [
    "hm-privacy-diagnostics": "false",
    "country": "US",
    "appplatform": "android_phone",
    "hm-privacy-ceip": "true",
    "timezone": TimeZone.current.identifier,
    "channel": "a100900101016",
    "vb": "202509151347",
    "cv": "151689_9.12.5",
    "appname": "com.huami.midong",
    "v": "2.0",
    "vn": "9.12.5",
    "apptoken": appToken,
    "lang": "en_US",
    "user-agent": "Zepp/9.12.5 (Pixel 4; Android 12; Density/2.75)",
    "accept-encoding": "gzip"
  ]
}

private let zeppLogoutHeaders: [String: String] = [
  "app_name": "com.huami.midong",
  "hm-privacy-ceip": "false",
  "accept-language": "en-US",
  "appname": "com.huami.midong",
  "cv": "151689_9.12.5",
  "v": "2.0",
  "appplatform": "android_phone",
  "vb": "202509151347",
  "vn": "9.12.5",
  "user-agent": "Zepp/9.12.5 (Pixel 4; Android 12; Density/2.75)",
  "content-type": "application/x-www-form-urlencoded; charset=UTF-8"
]

enum HelioKeychain {
  private static let service = "ZeppSync.AmazfitHelio"

  static func save(_ value: String, account: String) -> Bool {
    let data = Data(value.utf8)
    delete(account: account)
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
      kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
      kSecValueData as String: data
    ]
    return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
  }

  static func string(for account: String) -> String? {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne
    ]
    var item: CFTypeRef?
    guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
    return String(data: data, encoding: .utf8)
  }

  static func delete(account: String) {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: account
    ]
    SecItemDelete(query as CFDictionary)
  }
}

// MARK: - View model

final class HelioDirectViewModel: NSObject, ObservableObject {
  @Published var devices: [HelioBLEDevice] = []
  @Published var isScanning = false
  @Published var status = "Ready to connect…"
  @Published var logLines: [String] = []
  @Published var isAuthenticated = false
  @Published var sessionKeyHex: String?
  @Published var rawTemperatureSamples: [HelioSample] = []
  @Published var rawHRVSamples: [HelioSample] = []
  @Published var rawStepSamples: [HelioSample] = []
  @Published var rawSpo2Samples: [HelioSample] = []
  @Published var rawRespRateSamples: [HelioSample] = []
  @Published var rawRHRSamples: [HelioSample] = []
  private var autoSyncToHealthKit = UserDefaults.standard.bool(forKey: "isAutoSyncEnabled")
  @Published var authKeyHex = ""
  @Published var isFetchingZeppToken = false
  @Published var batteryLevel: Int?
  @Published var connectedDeviceName: String?
  @Published var isBluetoothPoweredOn = false

  private(set) var isAppInBackground = false

  func handleAppBackgrounded() {
    isAppInBackground = true
  }

  func handleAppForegrounded() {
    isAppInBackground = false
    didAttemptAutoConnect = false
    log("App foregrounded. Re-attempting connection if needed.")
    attemptAutoConnectIfPossible()
  }

  private var didAttemptAutoConnect = false
  private var isAutoConnecting = false
  private var didAutoFetchSavedSession = false

  var totalSamples: Int { rawTemperatureSamples.count + rawHRVSamples.count + rawStepSamples.count + rawSpo2Samples.count + rawRespRateSamples.count + rawRHRSamples.count }
  var fetchedHRVText: String { metricText(avg(rawHRVSamples.compactMap { $0.values["hrv"] })) }
  var fetchedTempText: String { metricText(avg(rawTemperatureSamples.compactMap { $0.values["temperature_c"] })) }
  var fetchedStepsText: String { String(format: "%.0f", rawStepSamples.compactMap { $0.values["steps"] }.reduce(0, +)) }
  var fetchedSpo2Text: String { metricText(avg(rawSpo2Samples.compactMap { $0.values["spo2"] })) }
  var fetchedRespRateText: String { metricText(avg(rawRespRateSamples.compactMap { $0.values["respiratory_rate"] })) }
  var fetchedRHRText: String { metricText(avg(rawRHRSamples.compactMap { $0.values["resting_hr"] })) }
  var canSync: Bool { peripheral?.state == .connected && chunkedWrite != nil && chunkedRead != nil && activityControl != nil && activityData != nil }

  private var central: CBCentralManager!
  private var peripheral: CBPeripheral?
  private var selectedAuthKey = Data()

  private let q = DispatchQueue(label: "helio.ble")
  private let chunkedWriteUUID = CBUUID(string: "00000016-0000-3512-2118-0009af100700")
  private let chunkedReadUUID  = CBUUID(string: "00000017-0000-3512-2118-0009af100700")
  private let activityControlUUID = CBUUID(string: "00000004-0000-3512-2118-0009af100700")
  private let activityDataUUID    = CBUUID(string: "00000005-0000-3512-2118-0009af100700")
  private let heartRateMeasurementUUID = CBUUID(string: "2A37")
  private let batteryLevelUUID = CBUUID(string: "2A19")

  private var chunkedWrite: CBCharacteristic?
  private var chunkedRead: CBCharacteristic?
  private var activityControl: CBCharacteristic?
  private var activityData: CBCharacteristic?
  private var heartRateChar: CBCharacteristic?
  private var batteryChar: CBCharacteristic?

  private var authPriv = Data()
  private var authPub = Data()
  private var chunkedEncoder = HuamiChunkedEncoder(mtu: 247)
  private var chunkedDecoder = HuamiChunkedDecoder()

  private var fetchPlan: [(UInt8, String)] = []
  private var currentFetch: FetchState?
  private var fetchStartDate = Calendar.current.startOfDay(for: Date())
  private var fetchEndDate = Date()
  private var pendingDirectFetchDate: Date?

  override init() {
    super.init()
    HealthManager.shared.authorize()
    central = CBCentralManager(delegate: self, queue: q, options: [
      CBCentralManagerOptionRestoreIdentifierKey: "com.zeppsync.centralManager"
    ])
    if let stored = HelioKeychain.string(for: Self.authKeychainAccount) {
      authKeyHex = stored
      selectedAuthKey = Data(hex: stored) ?? Data()
    }
  }

  private static let authKeychainAccount = "amazfit.helio.auth_key"
  private static let lastPeripheralIDDefaultsKey = "amazfit.helio.last_peripheral_id"
  private static let lastPeripheralNameDefaultsKey = "amazfit.helio.last_peripheral_name"

  func startFromSavedSession(autoFetchDate: Date = Date()) {
    loadStoredAuthKey()

    guard !authKeyHex.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

    // Open-and-read behavior: after the first Zepp login + device scan,
    // app launch should reconnect and run the same Auth + Fetch sequence automatically.
    if !didAutoFetchSavedSession {
      didAutoFetchSavedSession = true
      self.autoSyncToHealthKit = UserDefaults.standard.bool(forKey: "isAutoSyncEnabled")
      pendingDirectFetchDate = autoFetchDate
      configureFetchWindow(for: autoFetchDate)
      log("saved session found — queued automatic auth + fetch")
    }

    if canSync {
      runPendingDirectFetchIfReady()
    } else {
      attemptAutoConnectIfPossible()
    }
  }

  func loadStoredAuthKey() {
    if !authKeyHex.isEmpty { return }
    guard let stored = HelioKeychain.string(for: Self.authKeychainAccount) else {
      status = "سجل دخول Zepp مرة واحدة"
      return
    }
    authKeyHex = stored
    selectedAuthKey = Data(hex: stored) ?? Data()
    status = "Auth key موجود — جاري البحث عن آخر جهاز"
    log("loaded saved auth key from Keychain")
  }

  private func saveLastDevice(_ device: HelioBLEDevice) {
    UserDefaults.standard.set(device.identifier.uuidString, forKey: Self.lastPeripheralIDDefaultsKey)
    UserDefaults.standard.set(device.name, forKey: Self.lastPeripheralNameDefaultsKey)
    log("saved last device \(device.name) / \(device.identifier.uuidString)")
  }

  private func clearLastDevice() {
    UserDefaults.standard.removeObject(forKey: Self.lastPeripheralIDDefaultsKey)
    UserDefaults.standard.removeObject(forKey: Self.lastPeripheralNameDefaultsKey)
  }

  func attemptAutoConnectIfPossible() {
    guard !authKeyHex.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
    guard central.state == .poweredOn else { status = "انتظار Bluetooth…"; return }
    guard !didAttemptAutoConnect else { return }
    didAttemptAutoConnect = true

    if let p = peripheral {
      log("reconnecting to existing peripheral...")
      central.connect(p)
      return
    }

    let savedID = UserDefaults.standard.string(forKey: Self.lastPeripheralIDDefaultsKey)
    let savedName = UserDefaults.standard.string(forKey: Self.lastPeripheralNameDefaultsKey)

    if let savedID, let uuid = UUID(uuidString: savedID) {
      let restored = central.retrievePeripherals(withIdentifiers: [uuid])
      if let p = restored.first {
        let name = savedName ?? p.name ?? "Saved Amazfit"
        log("restored last peripheral from iOS cache: \(name)")
        connect(to: HelioBLEDevice(id: p.identifier, peripheral: p, name: name))
        return
      }
    }

    isAutoConnecting = true
    q.async {
      guard self.central.state == .poweredOn else { return }
      self.ui { self.devices.removeAll(); self.isScanning = true; self.status = "البحث عن آخر جهاز محفوظ…" }
      self.central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
      self.q.asyncAfter(deadline: .now() + 10) {
        guard self.isAutoConnecting else { return }
        self.isAutoConnecting = false
        self.central.stopScan()
        self.ui {
          self.isScanning = false
          if self.pendingDirectFetchDate != nil {
            self.status = "لم أجد الجهاز المحفوظ — افتح Scan مرة واحدة ثم اضغط Direct Fetch"
          } else {
            self.status = "لم أجد الجهاز المحفوظ — اضغط Scan مرة واحدة"
          }
        }
      }
    }
  }

  func clearStoredAuthKey() {
    HelioKeychain.delete(account: Self.authKeychainAccount)
    clearLastDevice()
    authKeyHex = ""
    selectedAuthKey = Data()
    isAuthenticated = false
    didAttemptAutoConnect = false
    isAutoConnecting = false
    didAutoFetchSavedSession = false
    pendingDirectFetchDate = nil
    status = "Auth key cleared"
    log("cleared saved auth key and last device")
  }

  func loginAndFetchAuthKey(email: String, password: String, serverBase: String) {
    let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !cleanEmail.isEmpty, !password.isEmpty else { return }
    isFetchingZeppToken = true
    status = "Logging in to Zepp…"
    log("zepp login started")
    Task { [weak self] in
      do {
        let result = try await ZeppAuthClient(serverBase: serverBase).fetchBluetoothAuthKey(email: cleanEmail, password: password)
        await MainActor.run {
          guard let self else { return }
          self.isFetchingZeppToken = false
          self.authKeyHex = result.authKeyHex
          self.selectedAuthKey = Data(hex: result.authKeyHex) ?? Data()
          _ = HelioKeychain.save(result.authKeyHex, account: Self.authKeychainAccount)
          self.status = "Auth key saved — اختر الجهاز مرة واحدة، وبعدها السحب تلقائي"
          self.didAttemptAutoConnect = false
          self.log("saved auth key for MAC \(result.mac) active=\(result.active ? "yes" : "no")")
          self.attemptAutoConnectIfPossible()
        }
      } catch {
        await MainActor.run {
          guard let self else { return }
          self.isFetchingZeppToken = false
          self.status = "Zepp login failed"
          self.log("zepp login error: \(error.localizedDescription)")
        }
      }
    }
  }

  func scan() {
    log("scan requested")
    isAutoConnecting = false
    q.async {
      guard self.central.state == .poweredOn else { self.ui { self.status = "Bluetooth غير جاهز" }; return }
      self.ui { self.devices.removeAll(); self.isScanning = true; self.status = "Scanning…" }
      self.central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
      self.q.asyncAfter(deadline: .now() + 12) {
        self.central.stopScan()
        self.ui { self.isScanning = false; self.status = "Scan complete: \(self.devices.count) found" }
      }
    }
  }

  func disconnect() {
    q.async {
      if let p = self.peripheral {
        self.central.cancelPeripheralConnection(p)
      }
    }
  }

  func connect(to device: HelioBLEDevice) {
    guard let key = Data(hex: authKeyHex), key.count == 16 else { log("auth key must be 16 bytes / 32 hex chars"); status = "سجل دخول Zepp أولًا لجلب Auth key"; return }
    selectedAuthKey = key
    saveLastDevice(device)
    pendingDirectFetchDate = Date() // Automatically fetch today's data upon connection
    q.async {
      self.central.stopScan()
      self.ui { self.isScanning = false; self.status = "Connecting to \(device.name)…" }
      self.peripheral = device.peripheral
      device.peripheral.delegate = self
      self.central.connect(device.peripheral, options: nil)
    }
  }

  func pushToAppleHealth(ignoreLastSync: Bool = true) {
    guard !rawHRVSamples.isEmpty else { return }
    
    let coreSleep = extractCoreSleep(from: rawHRVSamples)
    let filteredHRV = rawHRVSamples.filter { isWithin(date: $0.date, session: coreSleep) }
    let filteredTemp = rawTemperatureSamples.filter { isWithin(date: $0.date, session: coreSleep) }
    
    HealthManager.shared.saveHRVSamples(filteredHRV, ignoreLastSync: ignoreLastSync)
    HealthManager.shared.saveSleepTemperature(tempSamples: filteredTemp, hrvSamples: filteredHRV, ignoreLastSync: ignoreLastSync)
    HealthManager.shared.saveSteps(rawStepSamples, ignoreLastSync: ignoreLastSync)
    HealthManager.shared.saveSpo2(rawSpo2Samples, ignoreLastSync: ignoreLastSync)
    HealthManager.shared.saveRespiratoryRate(rawRespRateSamples, ignoreLastSync: ignoreLastSync)
    HealthManager.shared.saveRHR(rawRHRSamples, ignoreLastSync: ignoreLastSync)
    UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "lastSuccessfulSync")
    ui { self.status = "Synced to Apple Health!" }
  }

  private func extractCoreSleep(from samples: [HelioSample]) -> (start: Date, end: Date)? {
    let sorted = samples.sorted { $0.date < $1.date }
    guard !sorted.isEmpty else { return nil }
    
    var sessions: [(start: Date, end: Date, count: Int)] = []
    var currentStart = sorted[0].date
    var currentEnd = sorted[0].date
    var currentCount = 1
    
    for i in 1..<sorted.count {
      let sample = sorted[i]
      if sample.date.timeIntervalSince(currentEnd) > 7200 { // 2 hour gap splits sessions
        sessions.append((start: currentStart, end: currentEnd, count: currentCount))
        currentStart = sample.date
        currentCount = 0
      }
      currentEnd = sample.date
      currentCount += 1
    }
    sessions.append((start: currentStart, end: currentEnd, count: currentCount))
    
    return sessions.max { $0.count < $1.count }.map { ($0.start, $0.end) }
  }
  
  private func isWithin(date: Date, session: (start: Date, end: Date)?) -> Bool {
    guard let s = session else { return true } // if no session found, don't filter
    return date >= s.start && date <= s.end
  }

  func sync(date: Date, autoSyncToHealthKit: Bool = true) {
    self.autoSyncToHealthKit = autoSyncToHealthKit
    configureFetchWindow(for: date)

    guard !authKeyHex.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
      status = "سجل دخول Zepp مرة واحدة أولًا"
      log("direct fetch blocked: missing saved auth key")
      return
    }

    if canSync {
      pendingDirectFetchDate = nil
      q.async {
        self.resetSyncData()
        self.beginAuth()
      }
      return
    }

    pendingDirectFetchDate = date
    status = "Direct Fetch: جاري الاتصال ثم التوثيق والسحب…"
    log("direct fetch queued: will auto connect, auth, then fetch")
    didAttemptAutoConnect = false
    attemptAutoConnectIfPossible()
  }

  private func runPendingDirectFetchIfReady() {
    guard let date = pendingDirectFetchDate else { return }
    guard canSync else { return }
    pendingDirectFetchDate = nil
    configureFetchWindow(for: date)
    status = "Direct Fetch: متصل — جاري التوثيق ثم السحب…"
    q.async {
      self.resetSyncData()
      self.beginAuth()
    }
  }

  private func configureFetchWindow(for date: Date) {
    let start = Calendar.current.startOfDay(for: date)
    let nextDay = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86400)
    fetchStartDate = start.roundedToMinute()
    fetchEndDate = min(nextDay, Date()).roundedToMinute()
  }

  private func beginAuth() {
    guard let p = peripheral, let read = chunkedRead, selectedAuthKey.count == 16 else { log("missing auth chars"); return }
    do {
      let kp = try HuamiECDH.generateKeypair()
      authPriv = kp.privateKey; authPub = kp.publicKey
      chunkedDecoder = HuamiChunkedDecoder()
      chunkedEncoder = HuamiChunkedEncoder(mtu: 247)
      ui { self.status = "Authenticating…"; self.isAuthenticated = false; self.sessionKeyHex = nil }
      log("generated ECDH pub \(authPub.hex.prefix(24))…")
      p.setNotifyValue(true, for: read)
      q.asyncAfter(deadline: .now() + 0.4) { self.sendPubKeyCommand() }
      
      // Timeout: If ring ignores auth (because link is shared & already authenticated), proceed
      q.asyncAfter(deadline: .now() + 3.0) { [weak self] in
        guard let self = self else { return }
        if !self.isAuthenticated {
          self.log("Auth timed out. Assuming already authenticated over shared link.")
          self.ui { self.isAuthenticated = true; self.status = "Authenticated via shared link." }
          self.beginLegacyFetch()
        }
      }
    } catch { log("ECDH keypair error: \(error)") }
  }

  private func sendPubKeyCommand() {
    let payload = Data([0x04, 0x02, 0x00, 0x02]) + authPub
    sendChunked(endpoint: 0x0082, payload: payload)
    log("sent pub key cmd")
  }

  private func handleChunked(endpoint: UInt16, payload: Data) {
    guard endpoint == 0x0082, payload.count >= 3 else { log("chunked endpoint 0x\(String(endpoint, radix: 16)) \(payload.hex)"); return }
    let response = payload[0], cmd = payload[1], status = payload[2]
    if response != 0x10 { log("unexpected auth response \(payload.hex)"); return }
    if cmd == 0x04 { handlePubKeyReply(status: status, payload: payload) }
    else if cmd == 0x05 { handleSessionReply(status: status, payload: payload) }
    else { log("unknown auth cmd reply \(cmd)") }
  }

  private func handlePubKeyReply(status: UInt8, payload: Data) {
    guard status == 0x01 else { log("pub key failed status=0x\(String(status, radix: 16))"); return }
    guard payload.count >= 67 else { log("pub key reply too short: \(payload.count)"); return }
    let random = payload.subdata(in: 3..<19)
    let remotePub = payload.subdata(in: 19..<67)
    do {
      let shared = try HuamiECDH.generateShared(privateKey: authPriv, remotePublicKey: remotePub)
      let seq = UInt32(littleEndianData: shared.subdata(in: 0..<4))
      var session = Data(count: 16)
      for i in 0..<16 { session[i] = shared[i + 8] ^ selectedAuthKey[i] }
      let enc1 = try AES128.ecbEncrypt(key: selectedAuthKey, data: random)
      let enc2 = try AES128.ecbEncrypt(key: session, data: random)
      self.sessionKeyHex = session.hex
      log("derived session_key \(session.hex), seq=\(seq)")
      let cmd = Data([0x05]) + enc1 + enc2
      sendChunked(endpoint: 0x0082, payload: cmd)
      log("sent session key cmd")
    } catch { log("session derive error: \(error)") }
  }

  private func handleSessionReply(status: UInt8, payload: Data) {
    if status == 0x25 { ui { self.status = "Wrong auth key" }; log("wrong auth key"); return }
    guard status == 0x01 else { log("session failed status=0x\(String(status, radix: 16))"); return }
    ui { self.isAuthenticated = true; self.status = "AUTH SUCCESS — fetching…" }
    log("AUTH SUCCESS")
    ui { self.beginLegacyFetch() }
  }

  private func sendChunked(endpoint: UInt16, payload: Data) {
    guard let p = peripheral, let write = chunkedWrite else { log("missing chunked write char"); return }
    for chunk in chunkedEncoder.encode(endpoint: endpoint, data: payload) {
      p.writeValue(chunk, for: write, type: .withoutResponse)
      log("-> chunk \(chunk.count)B \(chunk.hex.prefix(60))")
    }
  }

  private func beginLegacyFetch() {
    guard let p = peripheral, let ctrl = activityControl, let data = activityData else { log("missing legacy chars"); return }
    p.setNotifyValue(true, for: ctrl)
    p.setNotifyValue(true, for: data)
    if let batChar = batteryChar { p.readValue(for: batChar); p.setNotifyValue(true, for: batChar) }
    fetchPlan = [
      (0x01, "activity"), (0x25, "spo2_normal"), (0x2E, "temperature"),
      (0x38, "sleep_respiratory_rate"), (0x3A, "resting_hr"), (0x49, "hrv")
    ]
    q.asyncAfter(deadline: .now() + 0.4) { self.startNextType() }
  }

  private func startNextType() {
    guard !fetchPlan.isEmpty else { 
      ui { self.status = "Fetch complete — \(self.totalSamples) samples" }
      log("fetch complete")
      if self.autoSyncToHealthKit {
        self.pushToAppleHealth(ignoreLastSync: false)
      }
      
      // Stop live notifications so ZeppSync is silent on the shared BLE link
      if let p = peripheral {
        if let ctrl = activityControl { p.setNotifyValue(false, for: ctrl) }
        if let data = activityData { p.setNotifyValue(false, for: data) }
      }
      return 
    }
    let next = fetchPlan.removeFirst()
    let since = fetchStartDate
    currentFetch = FetchState(code: next.0, name: next.1, since: since, roundStart: since, data: Data(), lastCounter: nil, rounds: 0, parsed: 0)
    log("=== \(next.1) 0x\(String(format: "%02X", next.0)) ===")
    startCurrentRound()
  }

  private func startCurrentRound() {
    guard var st = currentFetch, let p = peripheral, let ctrl = activityControl else { return }
    st.data.removeAll(); st.lastCounter = nil; st.rounds += 1
    currentFetch = st
    var cmd = Data([0x01, st.code])
    cmd.append(HuamiTime.bytes(from: st.since))
    p.writeValue(cmd, for: ctrl, type: .withoutResponse)
    log("start date \(st.name) since=\(st.since)")
  }

  private func handleControl(_ value: Data) {
    guard var st = currentFetch, value.count >= 3 else { log("control \(value.hex)"); return }
    let response = value[0], cmd = value[1], status = value[2]
    guard response == 0x10 else { log("control non-response \(value.hex)"); return }

    if cmd == 0x01 {
      if status != 0x01 { finishType(status: "start rejected 0x\(String(status, radix: 16))"); return }
      guard let parsed = HuamiTime.parseStartDate(value) else { finishType(status: "bad start reply"); return }
      st.roundStart = parsed.start
      currentFetch = st
      log("round \(st.rounds) expected=\(parsed.expected) start=\(parsed.start)")
      if parsed.expected == 0 { sendAckThenFinish(status: "ok (no data in window)"); return }
      peripheral?.writeValue(Data([0x02]), for: activityControl!, type: .withoutResponse)
    } else if cmd == 0x02 {
      if status != 0x01 { finishType(status: "fetch failed 0x\(String(status, radix: 16))"); return }
      sendAckAndParseRound()
    } else if cmd == 0x03 {
      log("ack reply")
    } else {
      log("control cmd=0x\(String(cmd, radix: 16)) \(value.hex)")
    }
  }

  private func handleData(_ value: Data) {
    guard var st = currentFetch, !value.isEmpty else { return }
    let counter = value[0]
    if let last = st.lastCounter {
      let expected = last &+ 1
      if counter != expected { log("counter gap got=\(counter) exp=\(expected)") }
    }
    st.lastCounter = counter
    st.data.append(value.dropFirst())
    currentFetch = st
  }

  private func sendAckAndParseRound() {
    guard let p = peripheral, let ctrl = activityControl else { return }
    p.writeValue(Data([0x03, 0x09]), for: ctrl, type: .withoutResponse)
    guard var st = currentFetch else { return }
    let samples = HelioLegacyParser.parse(code: st.code, name: st.name, data: st.data, roundStart: st.roundStart)
    let daySamples = samples.filter { $0.date >= fetchStartDate && $0.date < fetchEndDate }
    st.parsed += daySamples.count
    append(samples: daySamples, for: st.code)
    log("raw \(st.data.count)B parsed \(daySamples.count) in selected day")
    if let last = samples.last?.date {
      let nextSince = last.addingTimeInterval(60)
      if st.rounds < 20 && nextSince < fetchEndDate && nextSince < Date().addingTimeInterval(-30) && nextSince > st.since {
        st.since = nextSince.roundedToMinute(); currentFetch = st; startCurrentRound(); return
      }
    }
    currentFetch = st
    finishType(status: "ok")
  }

  private func sendAckThenFinish(status: String) {
    if let p = peripheral, let ctrl = activityControl { p.writeValue(Data([0x03, 0x09]), for: ctrl, type: .withoutResponse) }
    finishType(status: status)
  }

  private func finishType(status: String) {
    let name = currentFetch?.name ?? "type"
    let parsed = currentFetch?.parsed ?? 0
    log("\(name): \(parsed) samples [\(status)]")
    currentFetch = nil
    q.asyncAfter(deadline: .now() + 0.2) { self.startNextType() }
  }

  private func append(samples: [HelioSample], for code: UInt8) {
    ui {
      let todaySamples = samples.filter { Calendar.current.isDateInToday($0.date) }
      
      switch code {
      case 0x01:
        let validSteps = samples.filter { ($0.values["steps"] ?? 0) > 0 }
        self.rawStepSamples.append(contentsOf: validSteps)
      case 0x25:
        let validSpo2 = samples.filter { let v = $0.values["spo2"] ?? 0; return v >= 50 && v <= 100 }
        self.rawSpo2Samples.append(contentsOf: validSpo2)
      case 0x38:
        let validResp = samples.filter { let v = $0.values["respiratory_rate"] ?? 0; return v > 0 }
        self.rawRespRateSamples.append(contentsOf: validResp)
      case 0x3A:
        let validRHR = samples.filter { let v = $0.values["resting_hr"] ?? 0; return v > 30 && v < 200 }
        self.rawRHRSamples.append(contentsOf: validRHR)
      case 0x2E:
        let validTemp = samples.filter { let v = $0.values["temperature_c"] ?? 0; return v >= 20 && v <= 45 }
        self.rawTemperatureSamples.append(contentsOf: validTemp)
      case 0x49:
        let validHRV = samples.filter { let v = $0.values["hrv"] ?? 0; return v >= 1 && v <= 250 }
        self.rawHRVSamples.append(contentsOf: validHRV)
      default: break
      }
    }
  }


  private func resetSyncData() {
    ui {
      self.rawTemperatureSamples = []; self.rawHRVSamples = []
      self.rawStepSamples = []; self.rawSpo2Samples = []; self.rawRespRateSamples = []; self.rawRHRSamples = []
      self.logLines.removeAll(keepingCapacity: true)
    }
  }

  private func log(_ s: String) { ui { self.logLines.append(s); if self.logLines.count > 300 { self.logLines.removeFirst(self.logLines.count - 300) } } }
  private func ui(_ block: @escaping () -> Void) { DispatchQueue.main.async(execute: block) }
  private func avg(_ x: [Double]) -> Double? { x.isEmpty ? nil : x.reduce(0,+) / Double(x.count) }
  private func metricText(_ value: Double?) -> String { guard let v = value else { return "—" }; return v >= 100 ? String(format: "%.0f", v) : String(format: "%.1f", v) }
}

struct HelioBLEDevice: Identifiable, Equatable {
  let id: UUID
  let peripheral: CBPeripheral
  let name: String

  /// Convenience alias used by the device list UI.
  /// CoreBluetooth exposes the stable iOS-side UUID through CBPeripheral.identifier.
  var identifier: UUID {
    peripheral.identifier
  }

  static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
}

extension HelioDirectViewModel: CBCentralManagerDelegate {
  nonisolated func centralManager(_ central: CBCentralManager, willRestoreState dict: [String : Any]) {
    Task { @MainActor in self.log("willRestoreState: waking up from background") }
    if let peripherals = dict[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral], let p = peripherals.first {
      Task { @MainActor in 
        self.peripheral = p
        p.delegate = self
        self.log("restored connection to \(p.name ?? "device")")
      }
    }
  }

  nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
    Task { @MainActor in
      self.isBluetoothPoweredOn = central.state == .poweredOn
      self.status = central.state == .poweredOn ? "Bluetooth جاهز" : "Bluetooth state: \(central.state.rawValue)"
      if central.state == .poweredOn { self.attemptAutoConnectIfPossible() }
    }
  }

  nonisolated func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String : Any], rssi RSSI: NSNumber) {
    let local = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name ?? "Unknown"
    let isLikelyHelio = local.lowercased().contains("helio") || local.lowercased().contains("amazfit") || local.lowercased().contains("zepp")
    guard isLikelyHelio else { return }
    Task { @MainActor in
      let d = HelioBLEDevice(id: peripheral.identifier, peripheral: peripheral, name: local)
      if !self.devices.contains(d) { self.devices.append(d); self.log("found \(local)") }

      if self.isAutoConnecting {
        let savedID = UserDefaults.standard.string(forKey: Self.lastPeripheralIDDefaultsKey)
        let savedName = UserDefaults.standard.string(forKey: Self.lastPeripheralNameDefaultsKey)
        let matchesSavedID = savedID == peripheral.identifier.uuidString
        let matchesSavedName = savedName != nil && savedName == local
        if matchesSavedID || matchesSavedName {
          self.isAutoConnecting = false
          self.log("auto connecting to saved device \(local)")
          self.connect(to: d)
        }
      }
    }
  }

  nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
    let pName = peripheral.name
    Task { @MainActor in 
      self.status = "Connected — discovering services"
      self.connectedDeviceName = pName ?? "Amazfit Helio Strap"
      self.log("connected \(pName ?? "device")") 
    }
    peripheral.delegate = self
    peripheral.discoverServices(nil)
  }

  nonisolated func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
    Task { @MainActor in self.status = "Connect failed"; self.log("connect failed: \(error?.localizedDescription ?? "unknown")") }
  }

  nonisolated func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
    Task { @MainActor in 
      self.status = "Disconnected"
      self.isAuthenticated = false
      self.connectedDeviceName = nil
      self.batteryLevel = nil
      self.chunkedWrite = nil
      self.chunkedRead = nil
      self.activityData = nil
      self.activityControl = nil
      self.log("disconnected") 
    }
  }
}

extension HelioDirectViewModel: CBPeripheralDelegate {
  nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
    if let error { Task { @MainActor in self.log("service discovery error: \(error)") }; return }
    for service in peripheral.services ?? [] { peripheral.discoverCharacteristics(nil, for: service) }
  }

  nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
    Task { @MainActor in
      if let error { self.log("char discovery error: \(error)"); return }
      for c in service.characteristics ?? [] {
        if c.uuid == self.chunkedWriteUUID { self.chunkedWrite = c; self.log("found chunked write") }
        if c.uuid == self.chunkedReadUUID { self.chunkedRead = c; self.log("found chunked read") }
        if c.uuid == self.activityControlUUID { self.activityControl = c; self.log("found legacy control") }
        if c.uuid == self.activityDataUUID { self.activityData = c; self.log("found legacy data") }
        if c.uuid == self.heartRateMeasurementUUID { self.heartRateChar = c; self.log("found live heart rate") }
        if c.uuid == self.batteryLevelUUID { self.batteryChar = c; self.log("found battery") }
      }
      if self.canSync {
        self.status = "Ready to authenticate and sync"
        if UserDefaults.standard.bool(forKey: "isAutoSyncEnabled") && self.pendingDirectFetchDate == nil {
          self.pendingDirectFetchDate = Date()
        }
        self.runPendingDirectFetchIfReady()
      }
    }
  }

  nonisolated func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
    guard let value = characteristic.value else { return }
    Task { @MainActor in
      if characteristic.uuid == self.chunkedReadUUID {
        self.log("<- chunk \(value.count)B \(value.hex.prefix(60))")
        if let result = self.chunkedDecoder.feed(value) { self.handleChunked(endpoint: result.endpoint, payload: result.payload) }
      } else if characteristic.uuid == self.activityControlUUID {
        self.handleControl(value)
      } else if characteristic.uuid == self.activityDataUUID {
        self.handleData(value)
      } else if characteristic.uuid == self.batteryLevelUUID {
        if let bat = value.first { self.ui { self.batteryLevel = Int(bat) } }
        self.log("battery \(value.hex)")
      }
    }
  }

  nonisolated func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
    if let error { Task { @MainActor in self.log("write error \(characteristic.uuid): \(error.localizedDescription)") } }
  }
}

// MARK: - Legacy parser

struct FetchState {
  var code: UInt8
  var name: String
  var since: Date
  var roundStart: Date
  var data: Data
  var lastCounter: UInt8?
  var rounds: Int
  var parsed: Int
}

struct HelioSample { let date: Date; let values: [String: Double] }

struct SleepInterval { let start: Date; let end: Date }

struct HelioLegacyParser {
  static func parse(code: UInt8, name: String, data: Data, roundStart: Date) -> [HelioSample] {
    switch code {
    case 0x01: return parseActivity(data, roundStart: roundStart)
    case 0x13: return parseStress(data, roundStart: roundStart)
    case 0x25: return parseSpo2(data, roundStart: roundStart)
    case 0x2E: return parseTemperature(data, roundStart: roundStart)
    case 0x38: return parseSleepRespRate(data)
    case 0x3A: return parseHR6(data, key: "resting_hr")
    case 0x3D: return parseHR6(data, key: "max_hr")
    case 0x49: return parseHRV(data)
    default: return []
    }
  }

  static func parseTemperature(_ data: Data, roundStart: Date) -> [HelioSample] {
    var out: [HelioSample] = []
    var ts = roundStart
    var i = 0
    while i + 8 <= data.count {
      let raw = Int16(littleEndianData: data.subdata(in: i+2..<i+4))
      out.append(.init(date: ts, values: ["temperature_c": Double(raw) / 100.0]))
      ts = ts.addingTimeInterval(60); i += 8
    }
    return out
  }

  static func parseActivity(_ data: Data, roundStart: Date) -> [HelioSample] {
    var out: [HelioSample] = []
    let size = (data.count % 8 == 0) ? 8 : 4
    var ts = roundStart
    var i = 0
    while i + size <= data.count {
      let kind = data[i], intensity = data[i+1], steps = data[i+2], hr = data[i+3]
      var values: [String: Double] = ["kind": Double(kind), "intensity": Double(intensity), "steps": Double(steps)]
      if hr != 0xFF && hr > 0 { values["hr"] = Double(hr) }
      out.append(.init(date: ts, values: values))
      ts = ts.addingTimeInterval(60); i += size
    }
    return out
  }

  static func parseStress(_ data: Data, roundStart: Date) -> [HelioSample] {
    var out: [HelioSample] = []; var ts = roundStart
    for b in data { if b != 0xFF { out.append(.init(date: ts, values: ["stress": Double(b)])) }; ts = ts.addingTimeInterval(60) }
    return out
  }

  static func parseSpo2(_ data: Data, roundStart: Date) -> [HelioSample] {
    guard data.first == 2 else { return [] }
    var out: [HelioSample] = []; var i = 1
    while i + 65 <= data.count {
      let sec = UInt32(littleEndianData: data.subdata(in: i..<i+4))
      let raw = Int8(bitPattern: data[i+4])
      let spo2 = raw < 0 ? Int(raw) + 128 : Int(raw)
      out.append(.init(date: Date(timeIntervalSince1970: TimeInterval(sec)), values: ["spo2": Double(spo2)]))
      i += 65
    }
    return out
  }

  static func parseHR6(_ data: Data, key: String) -> [HelioSample] {
    var out: [HelioSample] = []; var i = 0
    while i + 6 <= data.count {
      let sec = UInt32(littleEndianData: data.subdata(in: i..<i+4))
      let hr = data[i+5]
      if hr != 0xFF && hr > 0 { out.append(.init(date: Date(timeIntervalSince1970: TimeInterval(sec)), values: [key: Double(hr)])) }
      i += 6
    }
    return out
  }

  static func parseSleepRespRate(_ data: Data) -> [HelioSample] {
    var out: [HelioSample] = []; var i = 0
    while i + 8 <= data.count {
      let sec = UInt32(littleEndianData: data.subdata(in: i..<i+4))
      let rate = data[i+5]
      if rate != 0xFF && rate > 0 { out.append(.init(date: Date(timeIntervalSince1970: TimeInterval(sec)), values: ["respiratory_rate": Double(rate)])) }
      i += 8
    }
    return out
  }

  static func parseHRV(_ data: Data) -> [HelioSample] {
    var out: [HelioSample] = []; var i = 0
    while i + 6 <= data.count {
      let sec = UInt32(littleEndianData: data.subdata(in: i..<i+4))
      let hrv = data[i+5]
      if hrv != 0xFF && hrv > 0 { out.append(.init(date: Date(timeIntervalSince1970: TimeInterval(sec)), values: ["hrv": Double(hrv)])) }
      i += 6
    }
    return out
  }

  static func parseLiveHeartRate(_ data: Data) -> UInt8? {
    guard data.count >= 2 else { return nil }
    let flags = data[0]
    if flags & 0x01 == 0 { return data[1] }
    return nil
  }
}

// MARK: - Huami time helpers

struct HuamiTime {
  static func bytes(from date: Date) -> Data {
    let cal = Calendar.current
    let c = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date)
    let tzUnits = Int(TimeZone.current.secondsFromGMT(for: date) / 60 / 15) & 0xFF
    var out = Data()
    out.appendUInt16LE(UInt16(c.year ?? 2026))
    out.append(UInt8(c.month ?? 1)); out.append(UInt8(c.day ?? 1)); out.append(UInt8(c.hour ?? 0)); out.append(UInt8(c.minute ?? 0)); out.append(0); out.append(UInt8(tzUnits))
    return out
  }

  static func parseStartDate(_ data: Data) -> (expected: UInt32, start: Date)? {
    guard data.count >= 14 else { return nil }
    let expected = UInt32(littleEndianData: data.subdata(in: 3..<7))
    if expected == 0 { return (0, Date()) }
    let year = Int(UInt16(littleEndianData: data.subdata(in: 7..<9)))
    let month = Int(data[9]), day = Int(data[10]), hour = Int(data[11]), minute = Int(data[12]), second = Int(data[13])
    var comp = DateComponents(); comp.calendar = Calendar.current; comp.timeZone = TimeZone.current; comp.year = year; comp.month = month; comp.day = day; comp.hour = hour; comp.minute = minute; comp.second = second
    return (expected, comp.date ?? Date())
  }
}

// MARK: - Chunked 2021

struct HuamiChunkedEncoder {
  var mtu: Int
  private var writeHandle: UInt8 = 0

  init(mtu: Int) {
    self.mtu = mtu
    self.writeHandle = 0
  }

  mutating func encode(endpoint: UInt16, data: Data) -> [Data] {
    writeHandle &+= 1
    var chunks: [Data] = []
    var remaining = data.count
    var offset = 0
    var count: UInt8 = 0
    while remaining > 0 {
      let first = count == 0
      let header = first ? 11 : 5
      let maxPayload = max(1, (mtu - 3) - header)
      let take = min(remaining, maxPayload)
      var flags: UInt8 = first ? 0x01 : 0x00
      if remaining <= maxPayload { flags |= 0x02; flags |= 0x04 }
      var buf = Data([0x03, flags, 0x00, writeHandle, count])
      if first { buf.appendUInt32LE(UInt32(data.count)); buf.appendUInt16LE(endpoint) }
      buf.append(data.subdata(in: offset..<offset+take))
      chunks.append(buf)
      offset += take; remaining -= take; count &+= 1
    }
    return chunks
  }
}

struct HuamiChunkedDecoder {
  private var currentHandle: UInt8?
  private var currentType: UInt16 = 0
  private var currentLength = 0
  private var buffer = Data()

  init() {
    self.currentHandle = nil
    self.currentType = 0
    self.currentLength = 0
    self.buffer = Data()
  }

  mutating func feed(_ data: Data) -> (endpoint: UInt16, payload: Data)? {
    guard data.count >= 5, data[0] == 0x03 else { return nil }
    var i = 1
    let flags = data[i]; i += 1
    let encrypted = (flags & 0x08) != 0
    let first = (flags & 0x01) != 0
    let last = (flags & 0x02) != 0
    i += 1
    let handle = data[i]; i += 1
    _ = data[i]; i += 1
    if let h = currentHandle, h != handle { return nil }
    if first {
      guard data.count >= i + 6 else { return nil }
      var full = Int(UInt32(littleEndianData: data.subdata(in: i..<i+4))); i += 4
      if encrypted {
        let overflow = (full + 8) % 16
        full = full + 8 + (overflow == 0 ? 0 : 16 - overflow)
      }
      currentLength = full
      currentType = UInt16(littleEndianData: data.subdata(in: i..<i+2)); i += 2
      buffer.removeAll(keepingCapacity: true)
      currentHandle = handle
    }
    guard i <= data.count else { return nil }
    buffer.append(data.subdata(in: i..<data.count))
    if last {
      let payload = buffer.prefix(currentLength)
      let t = currentType
      reset()
      if encrypted { return nil }
      return (t, Data(payload))
    }
    return nil
  }
  private mutating func reset() { currentHandle = nil; currentType = 0; currentLength = 0; buffer.removeAll() }
}

// MARK: - Crypto

enum AES128 {
  static func cbcEncryptPKCS7(key: Data, iv: Data, data: Data) throws -> Data {
    guard key.count == kCCKeySizeAES128, iv.count == kCCBlockSizeAES128 else { throw NSError(domain: "AES", code: -10) }
    let outputCapacity = data.count + kCCBlockSizeAES128
    var out = Data(count: outputCapacity)
    var outLen: size_t = 0
    let status = out.withUnsafeMutableBytes { outBuf in
      data.withUnsafeBytes { dataBuf in
        key.withUnsafeBytes { keyBuf in
          iv.withUnsafeBytes { ivBuf in
            CCCrypt(
              CCOperation(kCCEncrypt),
              CCAlgorithm(kCCAlgorithmAES),
              CCOptions(kCCOptionPKCS7Padding),
              keyBuf.baseAddress,
              key.count,
              ivBuf.baseAddress,
              dataBuf.baseAddress,
              data.count,
              outBuf.baseAddress,
              outputCapacity,
              &outLen
            )
          }
        }
      }
    }
    guard status == kCCSuccess else { throw NSError(domain: "AES", code: Int(status)) }
    out.removeSubrange(outLen..<out.count)
    return out
  }

  static func ecbEncrypt(key: Data, data: Data) throws -> Data {
    guard key.count == kCCKeySizeAES128, data.count % kCCBlockSizeAES128 == 0 else { throw NSError(domain: "AES", code: -1) }
    let outputCapacity = data.count + kCCBlockSizeAES128
    let inputLength = data.count
    let keyLength = key.count
    var out = Data(count: outputCapacity)
    var outLen: size_t = 0
    let status = out.withUnsafeMutableBytes { outBuf in
      data.withUnsafeBytes { dataBuf in
        key.withUnsafeBytes { keyBuf in
          CCCrypt(
            CCOperation(kCCEncrypt),
            CCAlgorithm(kCCAlgorithmAES),
            CCOptions(kCCOptionECBMode),
            keyBuf.baseAddress,
            keyLength,
            nil,
            dataBuf.baseAddress,
            inputLength,
            outBuf.baseAddress,
            outputCapacity,
            &outLen
          )
        }
      }
    }
    guard status == kCCSuccess else { throw NSError(domain: "AES", code: Int(status)) }
    out.removeSubrange(outLen..<out.count)
    return out
  }
}

// Pure Swift port of Huami sect163k1 ECDH. Interop-focused, not constant-time.
enum HuamiECDH {
  static let curveDegree = 163
  static let words = 6
  static let mask: UInt32 = 0xFFFFFFFF
  static let polyLow: UInt32 = 0xC9
  static let polyW5: UInt32 = 0x08
  static let baseX: [UInt32] = [0xE8343E36, 0xD4994637, 0xA0991168, 0x86A2D57E, 0xF0EBA162, 0x00000003]
  static let baseY: [UInt32] = [0x797324F1, 0xB11C5C0C, 0xA2CDD545, 0x71A0094F, 0xD51FBC6C, 0x00000000]
  static let coeffB: [UInt32] = [0x4A3205FD, 0x512F7874, 0x1481EB10, 0xB8C953CA, 0x0A601907, 0x00000002]

  static func generateKeypair() throws -> (privateKey: Data, publicKey: Data) {
    for _ in 0..<64 {
      var privBytes = Data(count: 24)
      let rc = privBytes.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 24, $0.baseAddress!) }
      guard rc == errSecSuccess else { throw NSError(domain: "SecRandom", code: Int(rc)) }
      var priv = sanitize(bytesToBV(privBytes, n: 24))
      if degree(priv) < curveDegree / 2 { continue }
      let p = ptMul(baseX, baseY, priv)
      return (bvToBytes(priv, n: 24), bvToBytes(p.x, n: 24) + bvToBytes(p.y, n: 24))
    }
    throw NSError(domain: "ECDH", code: -1)
  }

  static func generateShared(privateKey: Data, remotePublicKey: Data) throws -> Data {
    guard privateKey.count == 24, remotePublicKey.count == 48 else { throw NSError(domain: "ECDH", code: -2) }
    let priv = sanitize(bytesToBV(privateKey, n: 24))
    let rx = bytesToBV(remotePublicKey.subdata(in: 0..<24), n: 24)
    let ry = bytesToBV(remotePublicKey.subdata(in: 24..<48), n: 24)
    guard !ptIsZero(rx, ry), ptOnCurve(rx, ry) else { throw NSError(domain: "ECDH", code: -3) }
    let s = ptMul(rx, ry, priv)
    return bvToBytes(s.x, n: 24) + bvToBytes(s.y, n: 24)
  }

  private static func zero() -> [UInt32] { Array(repeating: 0, count: words) }
  private static func isZero(_ v: [UInt32]) -> Bool { v.allSatisfy { $0 == 0 } }
  private static func isOne(_ v: [UInt32]) -> Bool { v[0] == 1 && v.dropFirst().allSatisfy { $0 == 0 } }
  private static func degree(_ v: [UInt32]) -> Int { for i in stride(from: words - 1, through: 0, by: -1) { if v[i] != 0 { return i * 32 + (32 - v[i].leadingZeroBitCount) } }; return 0 }
  private static func getBit(_ v: [UInt32], _ pos: Int) -> Bool { ((v[pos >> 5] >> UInt32(pos & 31)) & 1) == 1 }
  private static func xorInplace(_ a: inout [UInt32], _ b: [UInt32]) { for i in 0..<words { a[i] ^= b[i] } }
  private static func lshift1(_ v: inout [UInt32]) { var carry: UInt32 = 0; for i in 0..<words { let nc = (v[i] >> 31) & 1; v[i] = (v[i] << 1) | carry; carry = nc } }
  private static func lshift(_ input: [UInt32], _ n: Int) -> [UInt32] { var v = input; var n = n; while n >= 32 { for i in stride(from: words - 1, through: 1, by: -1) { v[i] = v[i-1] }; v[0] = 0; n -= 32 }; while n > 0 { lshift1(&v); n -= 1 }; return v }
  private static func reduceOnce(_ tmp: inout [UInt32]) { if ((tmp[5] >> 3) & 1) == 1 { tmp[5] ^= polyW5; tmp[0] ^= polyLow } }

  private static func gfMul(_ x: [UInt32], _ y: [UInt32]) -> [UInt32] {
    var tmp = x; var z = (y[0] & 1) == 1 ? x : zero()
    for i in 1..<curveDegree { lshift1(&tmp); reduceOnce(&tmp); if getBit(y, i) { xorInplace(&z, tmp) } }
    return z
  }

  private static func gfInv(_ x: [UInt32]) throws -> [UInt32] {
    if isZero(x) { throw NSError(domain: "GF", code: -1) }
    var u = x; var v = zero(); v[0] = polyLow; v[5] = polyW5
    var g = zero(); var z = zero(); z[0] = 1
    while !isOne(u) {
      var i = degree(u) - degree(v)
      if i < 0 { swap(&u, &v); swap(&g, &z); i = -i }
      var vs = lshift(v, i); var gs = lshift(g, i)
      xorInplace(&u, vs); xorInplace(&z, gs)
    }
    return z
  }

  private static func ptIsZero(_ x: [UInt32], _ y: [UInt32]) -> Bool { isZero(x) && isZero(y) }

  private static func ptDouble(_ x: [UInt32], _ y: [UInt32]) throws -> (x: [UInt32], y: [UInt32]) {
    if isZero(x) { return (x, zero()) }
    let inv = try gfInv(x)
    var l = gfMul(inv, y); var nx: [UInt32]; var ny = gfMul(x, x)
    xorInplace(&l, x)
    nx = gfMul(l, l)
    l[0] ^= 1
    xorInplace(&nx, l)
    let t = gfMul(l, nx)
    xorInplace(&ny, t)
    return (nx, ny)
  }

  private static func ptAdd(_ x1: [UInt32], _ y1: [UInt32], _ x2: [UInt32], _ y2: [UInt32]) throws -> (x: [UInt32], y: [UInt32]) {
    if ptIsZero(x2, y2) { return (x1, y1) }
    if ptIsZero(x1, y1) { return (x2, y2) }
    if x1 == x2 { if y1 == y2 { return try ptDouble(x1, y1) }; return (zero(), zero()) }
    var a = y1; xorInplace(&a, y2)
    var b = x1; xorInplace(&b, x2)
    let inv = try gfInv(b)
    let c = gfMul(inv, a)
    var d = gfMul(c, c); xorInplace(&d, c); xorInplace(&d, b); d[0] ^= 1
    var nx = x1; xorInplace(&nx, d)
    var t = gfMul(nx, c); xorInplace(&t, d)
    var ny = y1; xorInplace(&ny, t)
    return (d, ny)
  }

  private static func ptMul(_ x: [UInt32], _ y: [UInt32], _ exp: [UInt32]) -> (x: [UInt32], y: [UInt32]) {
    var tx = zero(), ty = zero()
    let bx = x, by = y
    for i in stride(from: degree(exp) - 1, through: 0, by: -1) {
      if let d = try? ptDouble(tx, ty) { tx = d.x; ty = d.y }
      if getBit(exp, i), let a = try? ptAdd(tx, ty, bx, by) { tx = a.x; ty = a.y }
    }
    return (tx, ty)
  }

  private static func ptOnCurve(_ x: [UInt32], _ y: [UInt32]) -> Bool {
    if ptIsZero(x, y) { return false }
    var a = gfMul(x, x); let b = gfMul(a, x); xorInplace(&a, b); xorInplace(&a, coeffB)
    let yy = gfMul(y, y); xorInplace(&a, yy)
    let xy = gfMul(x, y)
    return a == xy
  }

  private static func bytesToBV(_ data: Data, n: Int) -> [UInt32] {
    var v = zero()
    for i in 0..<min(n, data.count) { v[i / 4] |= UInt32(data[i]) << UInt32((i % 4) * 8) }
    return v
  }
  private static func bvToBytes(_ v: [UInt32], n: Int) -> Data { Data((0..<n).map { UInt8((v[$0 / 4] >> UInt32(($0 % 4) * 8)) & 0xFF) }) }
  private static func sanitize(_ p: [UInt32]) -> [UInt32] { var x = p; x[5] &= 0x03; return x }
}

// MARK: - Data helpers

extension Data {
  init?(hex: String) {
    let s = hex.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: " ", with: "")
    guard s.count % 2 == 0 else { return nil }
    var out = Data(); var i = s.startIndex
    while i < s.endIndex { let j = s.index(i, offsetBy: 2); guard let b = UInt8(s[i..<j], radix: 16) else { return nil }; out.append(b); i = j }
    self = out
  }
  var hex: String { map { String(format: "%02x", $0) }.joined() }
  mutating func appendUInt16LE(_ v: UInt16) { append(UInt8(v & 0xff)); append(UInt8((v >> 8) & 0xff)) }
  mutating func appendUInt32LE(_ v: UInt32) { append(UInt8(v & 0xff)); append(UInt8((v >> 8) & 0xff)); append(UInt8((v >> 16) & 0xff)); append(UInt8((v >> 24) & 0xff)) }
}

extension UInt16 { init(littleEndianData d: Data) { self = UInt16(d[0]) | (UInt16(d[1]) << 8) } }
extension UInt32 { init(littleEndianData d: Data) { self = UInt32(d[0]) | (UInt32(d[1]) << 8) | (UInt32(d[2]) << 16) | (UInt32(d[3]) << 24) } }
extension Int16 { init(littleEndianData d: Data) { self = Int16(bitPattern: UInt16(littleEndianData: d)) } }
extension Date { func roundedToMinute() -> Date { Date(timeIntervalSince1970: floor(timeIntervalSince1970 / 60) * 60) } }

// MARK: - HealthKit

class HealthManager {
  static let shared = HealthManager()
  let healthStore = HKHealthStore()

  func authorize() {
    guard HKHealthStore.isHealthDataAvailable() else { return }
    let identifiers: [HKQuantityTypeIdentifier] = [
      .heartRateVariabilitySDNN, .bodyTemperature, .stepCount,
      .oxygenSaturation, .respiratoryRate, .restingHeartRate
    ]
    let typesToShare = Set(identifiers.compactMap { HKQuantityType.quantityType(forIdentifier: $0) })
    healthStore.requestAuthorization(toShare: typesToShare, read: nil) { _, _ in }
  }

  func saveHRVSamples(_ samples: [HelioSample], ignoreLastSync: Bool = false) {
    guard UserDefaults.standard.object(forKey: "syncHRV") as? Bool ?? true else { return }
    guard HKHealthStore.isHealthDataAvailable() else { return }
    guard let hrvType = HKQuantityType.quantityType(forIdentifier: .heartRateVariabilitySDNN) else { return }
    
    let lastSync = UserDefaults.standard.double(forKey: "lastHRVSyncDate")
    var maxDate: Double = lastSync
    var hkSamples: [HKQuantitySample] = []
    
    for sample in samples {
      let ts = sample.date.timeIntervalSince1970
      if !ignoreLastSync {
        guard ts > lastSync else { continue }
      }
      guard let value = sample.values["hrv"] else { continue }
      
      let quantity = HKQuantity(unit: HKUnit.secondUnit(with: .milli), doubleValue: value)
      let metadata: [String: Any] = [
        HKMetadataKeySyncIdentifier: "helio_hrv_\(Int(ts))",
        HKMetadataKeySyncVersion: 1
      ]
      let hkSample = HKQuantitySample(type: hrvType, quantity: quantity, start: sample.date, end: sample.date, metadata: metadata)
      hkSamples.append(hkSample)
      if ts > maxDate { maxDate = ts }
    }
    
    guard !hkSamples.isEmpty else { return }
    healthStore.save(hkSamples) { success, error in
      if success {
        UserDefaults.standard.set(maxDate, forKey: "lastHRVSyncDate")
      } else if let error = error {
        print("Error saving HRV to HealthKit: \(error.localizedDescription)")
      }
    }
  }
  func saveSleepTemperature(tempSamples: [HelioSample], hrvSamples: [HelioSample], ignoreLastSync: Bool = false) {
    guard UserDefaults.standard.object(forKey: "syncSkinTemp") as? Bool ?? true else { return }
    guard HKHealthStore.isHealthDataAvailable() else { return }
    guard let tempType = HKQuantityType.quantityType(forIdentifier: .bodyTemperature) else { return }
    guard !tempSamples.isEmpty, !hrvSamples.isEmpty else { return }

    let lastSync = UserDefaults.standard.double(forKey: "lastAverageTempSyncDate")

    guard let sleepStart = hrvSamples.map({ $0.date }).min(),
          let sleepEnd = hrvSamples.map({ $0.date }).max() else { return }

    let validSleepTemps = tempSamples.filter { 
      (ignoreLastSync || $0.date.timeIntervalSince1970 > lastSync) &&
      $0.date >= sleepStart && $0.date <= sleepEnd 
    }

    guard !validSleepTemps.isEmpty else { return }

    let newMaxDate = validSleepTemps.map({ $0.date.timeIntervalSince1970 }).max() ?? lastSync
    let maxDate = max(lastSync, newMaxDate)

    let averageTemp = validSleepTemps.compactMap({ $0.values["temperature_c"] }).reduce(0, +) / Double(validSleepTemps.count)
    let quantity = HKQuantity(unit: HKUnit.degreeCelsius(), doubleValue: averageTemp)
    let metadata: [String: Any] = [
      HKMetadataKeySyncIdentifier: "helio_temp_\(Int(sleepStart.timeIntervalSince1970))",
      HKMetadataKeySyncVersion: 1
    ]
    let sample = HKQuantitySample(type: tempType, quantity: quantity, start: sleepStart, end: sleepEnd, metadata: metadata)

    healthStore.save([sample]) { success, error in
      if success {
        UserDefaults.standard.set(maxDate, forKey: "lastAverageTempSyncDate")
      } else if let error = error {
        print("Error saving sleep Temp to HealthKit: \(error.localizedDescription)")
      }
    }
  }

  func saveSteps(_ samples: [HelioSample], ignoreLastSync: Bool = false) {
    guard UserDefaults.standard.bool(forKey: "syncSteps") else { return }
    guard HKHealthStore.isHealthDataAvailable(), let type = HKQuantityType.quantityType(forIdentifier: .stepCount) else { return }
    let lastSync = UserDefaults.standard.double(forKey: "lastStepSyncDate")
    var maxDate = lastSync
    var hkSamples: [HKQuantitySample] = []
    
    for sample in samples {
      let ts = sample.date.timeIntervalSince1970
      if !ignoreLastSync { guard ts > lastSync else { continue } }
      guard let value = sample.values["steps"] else { continue }
      
      let quantity = HKQuantity(unit: HKUnit.count(), doubleValue: value)
      let metadata: [String: Any] = [HKMetadataKeySyncIdentifier: "helio_step_\(Int(ts))", HKMetadataKeySyncVersion: 1]
      let hkSample = HKQuantitySample(type: type, quantity: quantity, start: sample.date, end: sample.date.addingTimeInterval(60), metadata: metadata)
      hkSamples.append(hkSample)
      if ts > maxDate { maxDate = ts }
    }
    guard !hkSamples.isEmpty else { return }
    healthStore.save(hkSamples) { success, _ in if success { UserDefaults.standard.set(maxDate, forKey: "lastStepSyncDate") } }
  }

  func saveSpo2(_ samples: [HelioSample], ignoreLastSync: Bool = false) {
    guard UserDefaults.standard.bool(forKey: "syncSpO2") else { return }
    guard HKHealthStore.isHealthDataAvailable(), let type = HKQuantityType.quantityType(forIdentifier: .oxygenSaturation) else { return }
    let lastSync = UserDefaults.standard.double(forKey: "lastSpo2SyncDate")
    var maxDate = lastSync
    var hkSamples: [HKQuantitySample] = []
    
    for sample in samples {
      let ts = sample.date.timeIntervalSince1970
      if !ignoreLastSync { guard ts > lastSync else { continue } }
      guard let value = sample.values["spo2"] else { continue }
      
      let quantity = HKQuantity(unit: HKUnit.percent(), doubleValue: value / 100.0)
      let metadata: [String: Any] = [HKMetadataKeySyncIdentifier: "helio_spo2_\(Int(ts))", HKMetadataKeySyncVersion: 1]
      let hkSample = HKQuantitySample(type: type, quantity: quantity, start: sample.date, end: sample.date, metadata: metadata)
      hkSamples.append(hkSample)
      if ts > maxDate { maxDate = ts }
    }
    guard !hkSamples.isEmpty else { return }
    healthStore.save(hkSamples) { success, _ in if success { UserDefaults.standard.set(maxDate, forKey: "lastSpo2SyncDate") } }
  }

  func saveRespiratoryRate(_ samples: [HelioSample], ignoreLastSync: Bool = false) {
    guard UserDefaults.standard.bool(forKey: "syncRespRate") else { return }
    guard HKHealthStore.isHealthDataAvailable(), let type = HKQuantityType.quantityType(forIdentifier: .respiratoryRate) else { return }
    let lastSync = UserDefaults.standard.double(forKey: "lastRespRateSyncDate")
    var maxDate = lastSync
    var hkSamples: [HKQuantitySample] = []
    
    for sample in samples {
      let ts = sample.date.timeIntervalSince1970
      if !ignoreLastSync { guard ts > lastSync else { continue } }
      guard let value = sample.values["respiratory_rate"] else { continue }
      
      let quantity = HKQuantity(unit: HKUnit.count().unitDivided(by: .minute()), doubleValue: value)
      let metadata: [String: Any] = [HKMetadataKeySyncIdentifier: "helio_resp_\(Int(ts))", HKMetadataKeySyncVersion: 1]
      let hkSample = HKQuantitySample(type: type, quantity: quantity, start: sample.date, end: sample.date, metadata: metadata)
      hkSamples.append(hkSample)
      if ts > maxDate { maxDate = ts }
    }
    guard !hkSamples.isEmpty else { return }
    healthStore.save(hkSamples) { success, _ in if success { UserDefaults.standard.set(maxDate, forKey: "lastRespRateSyncDate") } }
  }

  func saveRHR(_ samples: [HelioSample], ignoreLastSync: Bool = false) {
    guard UserDefaults.standard.bool(forKey: "syncRHR") else { return }
    guard HKHealthStore.isHealthDataAvailable(), let type = HKQuantityType.quantityType(forIdentifier: .restingHeartRate) else { return }
    let lastSync = UserDefaults.standard.double(forKey: "lastRHRSyncDate")
    var maxDate = lastSync
    var hkSamples: [HKQuantitySample] = []
    
    for sample in samples {
      let ts = sample.date.timeIntervalSince1970
      if !ignoreLastSync { guard ts > lastSync else { continue } }
      guard let value = sample.values["resting_hr"] else { continue }
      
      let quantity = HKQuantity(unit: HKUnit.count().unitDivided(by: .minute()), doubleValue: value)
      let metadata: [String: Any] = [HKMetadataKeySyncIdentifier: "helio_rhr_\(Int(ts))", HKMetadataKeySyncVersion: 1]
      let hkSample = HKQuantitySample(type: type, quantity: quantity, start: sample.date, end: sample.date, metadata: metadata)
      hkSamples.append(hkSample)
      if ts > maxDate { maxDate = ts }
    }
    guard !hkSamples.isEmpty else { return }
    healthStore.save(hkSamples) { success, _ in if success { UserDefaults.standard.set(maxDate, forKey: "lastRHRSyncDate") } }
  }

  func resetSyncState() {
    UserDefaults.standard.removeObject(forKey: "lastHRVSyncDate")
    UserDefaults.standard.removeObject(forKey: "lastAverageTempSyncDate")
  }
}

// MARK: - Smart Health Sync UI

struct SmartHealthSyncSheet: View {
    @ObservedObject var vm: HelioDirectViewModel
    @Environment(\.dismiss) var dismiss
    
    var fetchDate: Date
    var isPushOnly: Bool
    
    @State private var syncProgress: CGFloat = 0.0
    @State private var isAnimatingCloud = false
    @State private var isPaused = false
    @State private var isCompleted = false
    
    // Using a timer to simulate progress up to 100% since BLE stream size is unknown
    let timer = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()
    
    var body: some View {
        VStack(spacing: 30) {

            if isCompleted {
                HStack {
                    Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                    Text("Sync Complete").font(.title2).fontWeight(.bold)
                }
                .padding(.top, 24)
            } else {
                Text("Sync")
                    .font(.title2)
                    .fontWeight(.bold)
                    .padding(.top, 24)
            }
            
            // Devices connected with cloud
            HStack {
                VStack {
                    Image(systemName: "applewatch")
                        .font(.system(size: 40))
                        .foregroundColor(.gray.opacity(0.5))
                    Text("Helio\nDevice")
                        .font(.caption)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                }
                
                Spacer()
                
                // Animated dashed line
                GeometryReader { geo in
                    HStack(spacing: 4) {
                        ForEach(0..<Int(geo.size.width / 8), id: \.self) { _ in
                            Rectangle()
                                .fill(Color.gray.opacity(0.3))
                                .frame(width: 4, height: 2)
                        }
                    }
                    .overlay(
                        Image(systemName: "cloud.fill")
                            .font(.system(size: 24))
                            .foregroundColor(.gray)
                            .offset(y: isAnimatingCloud ? -5 : 5)
                            .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: isAnimatingCloud)
                    )
                }
                .frame(height: 40)
                
                Spacer()
                
                VStack {
                    Image(systemName: "iphone")
                        .font(.system(size: 40))
                        .foregroundColor(.gray.opacity(0.5))
                    Text("iPhone")
                        .font(.caption)
                        .foregroundColor(.gray)
                }
            }
            .padding(.horizontal, 40)
            
            // Progress Section
            VStack(spacing: 12) {
                Text("Sync progress")
                    .font(.headline)
                    .foregroundColor(.gray)
                
                HStack(spacing: 4) {
                    let totalBars = 20
                    let filledBars = Int(syncProgress * CGFloat(totalBars))
                    
                    ForEach(0..<totalBars, id: \.self) { index in
                        Capsule()
                            .fill(index < filledBars ? Color.orange : Color.gray.opacity(0.2))
                            .frame(width: 6, height: 24)
                    }
                    
                    Text("\(Int(syncProgress * 100))%")
                        .font(.subheadline.bold())
                        .foregroundColor(.orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.orange.opacity(0.1))
                        .cornerRadius(6)
                }
                

            }
            
            // Details Card
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Image(systemName: "info.circle")
                    Text("Sync Details")
                        .font(.headline)
                        .foregroundColor(.primary)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.bottom, 8)
                
                DetailRow(title: "Date", value: DateFormatter.localizedString(from: fetchDate, dateStyle: .medium, timeStyle: .none))
                let remainingSeconds = Int((1.0 - syncProgress) * 60)
                DetailRow(title: "Transfer time remaining", value: "\(remainingSeconds)s")
            }
            .padding()
            .background(Color(uiColor: .systemGray5))
            .cornerRadius(16)
            .padding(.horizontal)
            
            // Buttons
            if isCompleted {
                Button(action: {
                    dismiss()
                }) {
                    Text("Done")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.green)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                }
                .padding(.horizontal)
            } else {
                HStack(spacing: 16) {
                    Button(action: {
                        dismiss()
                    }) {
                        HStack {
                            Image(systemName: "slash.circle")
                            Text("Cancel")
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(uiColor: .systemGray5))
                        .foregroundColor(.primary)
                        .cornerRadius(12)
                    }
                    
                    Button(action: {
                        isPaused.toggle()
                    }) {
                        HStack {
                            Image(systemName: isPaused ? "play.fill" : "pause.fill")
                            Text(isPaused ? "Resume" : "Pause")
                        }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.orange)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                    }
                }
                .padding(.horizontal)
            }
        }
        .padding(.top, 10)
        .padding(.bottom, 24)
        .onAppear {
            isAnimatingCloud = true
            if !isPushOnly {
                vm.sync(date: fetchDate)
            }
        }
        .onReceive(timer) { _ in
            if !isPaused && !isCompleted {
                if syncProgress < 1.0 {
                    syncProgress += 0.01 
                } else {
                    isCompleted = true
                    isAnimatingCloud = false
                    if isPushOnly {
                        vm.pushToAppleHealth()
                    }
                }
            }
        }
    }
}

struct DetailRow: View {
    let title: String
    let value: String
    
    var body: some View {
        HStack {
            Text(title)
                .foregroundColor(.gray)
            Spacer()
            Text(value)
                .foregroundColor(.secondary)
        }
        .font(.subheadline)
    }
}

struct HealthMetricCard: View {
    let title: String
    let icon: String
    let value: String
    let unit: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title3)
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
            }
            .foregroundColor(.secondary)

            Spacer()

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
                if !unit.isEmpty && value != "--" {
                    Text(unit)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding()
        .cardBackground()
    }
}
