import HealthKit
import Foundation

if #available(macOS 13.0, *) {
    let t = HKQuantityType.quantityType(forIdentifier: .appleSleepingWristTemperature)
    print("appleSleepingWristTemperature exists: \(t != nil)")
}
let t2 = HKQuantityType.quantityType(forIdentifier: .bodyTemperature)
print("bodyTemperature exists: \(t2 != nil)")
