import CoreLocation
import Flutter
import Foundation
import UIKit
import UserNotifications

// MARK: - Waynote Core Types (20-region iOS limit enforced)

public struct WaynoteGeofenceSpec: Codable, Equatable, Sendable {
    public let id: String
    public let lat: Double
    public let lng: Double
    public let radiusM: Double
    public let isOuterRing: Bool

    public init(id: String, lat: Double, lng: Double, radiusM: Double, isOuterRing: Bool) {
        self.id = id
        self.lat = lat
        self.lng = lng
        self.radiusM = radiusM
        self.isOuterRing = isOuterRing
    }
}

public struct WaynoteWidgetSnapshot: Codable, Equatable, Sendable {
    public let areaName: String
    public let subtitle: String
    public let accentHex: String
    public let offline: Bool
    public let updatedAtISO8601: String
}

public enum WaynoteIosGeofencePolicy {
    public static let hardLimit = 20
    public static let outerRefreshRingID = "__waynote_refresh_ring__"

    public static func capToOsLimit(_ fences: [WaynoteGeofenceSpec]) -> [WaynoteGeofenceSpec] {
        let outer = fences.first(where: { $0.isOuterRing })
        let inner = fences.filter { !$0.isOuterRing }
        let innerSlots = outer == nil ? hardLimit : (hardLimit - 1)
        var result = Array(inner.prefix(innerSlots))
        if let outer {
            result.append(outer)
        }
        return result
    }
}

// MARK: - Native iOS Location Bridge (Crash-proof CLLocationManager Region Monitoring + SLC)
// NOTE: Replaced CLMonitor after real-device crash logs
// showed CoreLocation CLMonitor.init(_:) throwing NSAssertionHandler SIGABRT when concurrently initialized.
// CLLocationManager region monitoring enforces the same 20-region limit, persists across force-quit
// & reboot, uses zero continuous GPS, and never throws uncatchable Objective-C exceptions.

final class WaynoteLocationBridge: NSObject, CLLocationManagerDelegate {
    static let shared = WaynoteLocationBridge()
    static let widgetKey = "waynote_widget_snapshot"
    static let stateKey = "waynote_persisted_state_v1"
    static let missedEventsKey = "waynote_missed_area_ids"

    private let locationManager = CLLocationManager()
    private var eventSink: (([String: Any]) -> Void)?
    private var oneShotCompletion: (([String: Any]?) -> Void)?

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.allowsBackgroundLocationUpdates = false
        locationManager.pausesLocationUpdatesAutomatically = true
    }

    func setEventSink(_ sink: (([String: Any]) -> Void)?) {
        eventSink = sink
    }

    func bootstrapOnLaunch() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if self.locationManager.authorizationStatus == .authorizedAlways {
                self.locationManager.startMonitoringSignificantLocationChanges()
            }
        }
    }

    func syncGeofences(_ rawFences: [WaynoteGeofenceSpec]) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            guard self.locationManager.authorizationStatus == .authorizedAlways,
                  CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self) else {
                return
            }

            let capped = WaynoteIosGeofencePolicy.capToOsLimit(rawFences)
            for region in self.locationManager.monitoredRegions {
                self.locationManager.stopMonitoring(for: region)
            }

            let maxR = self.locationManager.maximumRegionMonitoringDistance
            for fence in capped {
                let safeRadius = max(100.0, min(fence.radiusM, maxR))
                let center = CLLocationCoordinate2D(latitude: fence.lat, longitude: fence.lng)
                let region = CLCircularRegion(center: center, radius: safeRadius, identifier: fence.id)
                region.notifyOnEntry = true
                region.notifyOnExit = true
                self.locationManager.startMonitoring(for: region)
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        if region.identifier != WaynoteIosGeofencePolicy.outerRefreshRingID {
            var queue = UserDefaults.standard.stringArray(forKey: Self.missedEventsKey) ?? []
            if !queue.contains(region.identifier) {
                queue.append(region.identifier)
                UserDefaults.standard.set(queue, forKey: Self.missedEventsKey)
            }
        }
        emitEvent([
            "type": region.identifier == WaynoteIosGeofencePolicy.outerRefreshRingID ? "refresh_ring" : "region_enter",
            "id": region.identifier,
            "timestampMs": Int(Date().timeIntervalSince1970 * 1000)
        ])
    }

    func consumeMissedAreaIds() -> [String] {
        let items = UserDefaults.standard.stringArray(forKey: Self.missedEventsKey) ?? []
        UserDefaults.standard.removeObject(forKey: Self.missedEventsKey)
        return items
    }

    func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        emitEvent([
            "type": "region_exit",
            "id": region.identifier,
            "timestampMs": Int(Date().timeIntervalSince1970 * 1000)
        ])
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        let payload: [String: Any] = [
            "type": "slc",
            "lat": loc.coordinate.latitude,
            "lng": loc.coordinate.longitude,
            "accuracyM": loc.horizontalAccuracy,
            "timestampMs": Int(loc.timestamp.timeIntervalSince1970 * 1000)
        ]
        if let pending = oneShotCompletion {
            oneShotCompletion = nil
            pending(payload)
        }
        emitEvent(payload)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if let pending = oneShotCompletion {
            oneShotCompletion = nil
            pending(nil)
        }
    }

    /// Single low-power location fix (never continuous GPS).
    func requestOneShotLocation(completion: @escaping ([String: Any]?) -> Void) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { completion(nil); return }
            let status = self.locationManager.authorizationStatus
            guard status == .authorizedWhenInUse || status == .authorizedAlways else {
                completion(nil)
                return
            }
            if let cached = self.locationManager.location,
               abs(cached.timestamp.timeIntervalSinceNow) < 120 {
                completion([
                    "lat": cached.coordinate.latitude,
                    "lng": cached.coordinate.longitude,
                    "accuracyM": cached.horizontalAccuracy
                ])
                return
            }
            self.oneShotCompletion = completion
            self.locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
            self.locationManager.requestLocation()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus == .authorizedAlways {
            manager.startMonitoringSignificantLocationChanges()
        }
        emitEvent(["type": "health_changed"])
    }

    private func emitEvent(_ payload: [String: Any]) {
        DispatchQueue.main.async { [weak self] in
            self?.eventSink?(payload)
        }
    }

    func requestWhileUsing() {
        DispatchQueue.main.async { [weak self] in
            self?.locationManager.requestWhenInUseAuthorization()
        }
    }

    func requestAlways() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if self.locationManager.authorizationStatus == .notDetermined {
                self.locationManager.requestWhenInUseAuthorization()
            } else {
                self.locationManager.requestAlwaysAuthorization()
            }
        }
    }

    func requestNotificationPermission(completion: @escaping (Bool) -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
            DispatchQueue.main.async { completion(granted) }
        }
    }

    func showLocalNotification(id: String, title: String, body: String, delaySeconds: Double) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger: UNNotificationTrigger? = delaySeconds >= 1
            ? UNTimeIntervalNotificationTrigger(timeInterval: delaySeconds, repeats: false)
            : nil
        let req = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
    }

    func loadStateJson() -> String? {
        UserDefaults.standard.string(forKey: Self.stateKey)
    }

    func saveStateJson(_ json: String) {
        UserDefaults.standard.set(json, forKey: Self.stateKey)
    }

    func clearStateJson() {
        UserDefaults.standard.removeObject(forKey: Self.stateKey)
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            for region in self.locationManager.monitoredRegions {
                self.locationManager.stopMonitoring(for: region)
            }
        }
    }

    func openAppSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        DispatchQueue.main.async {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }

    func healthSnapshot() -> [String: Any] {
        let perm: String
        switch locationManager.authorizationStatus {
        case .authorizedAlways: perm = "always"
        case .authorizedWhenInUse: perm = "whileUsing"
        default: perm = "denied"
        }
        return [
            "platform": "iOS",
            "permission": perm,
            "preciseLocation": locationManager.accuracyAuthorization == .fullAccuracy,
            "lowPowerMode": ProcessInfo.processInfo.isLowPowerModeEnabled,
            "batteryOptimizationIgnored": true,
            "samsungDeepSleepDetected": false,
            "activeGeofenceCount": locationManager.monitoredRegions.count,
            "osGeofenceLimit": WaynoteIosGeofencePolicy.hardLimit
        ]
    }

    func updateWidgetSnapshot(_ snapshot: WaynoteWidgetSnapshot) {
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: Self.widgetKey)
        }
    }
}

// MARK: - AppDelegate (Flutter 3.50 UIScene / ImplicitEngine compatible)

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, FlutterStreamHandler {
    private var eventSink: FlutterEventSink?

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        WaynoteLocationBridge.shared.bootstrapOnLaunch()
        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
        GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

        let messenger = engineBridge.applicationRegistrar.messenger()
        let bridge = WaynoteLocationBridge.shared

        let methodChannel = FlutterMethodChannel(
            name: "com.waynote.app/location",
            binaryMessenger: messenger
        )
        methodChannel.setMethodCallHandler { call, result in
            let args = call.arguments as? [String: Any] ?? [:]
            switch call.method {
            case "getHealth":
                result(bridge.healthSnapshot())
            case "syncGeofences":
                let list = (args["fences"] as? [[String: Any]] ?? []).compactMap { dict -> WaynoteGeofenceSpec? in
                    guard let id = dict["id"] as? String,
                          let lat = dict["lat"] as? Double,
                          let lng = dict["lng"] as? Double,
                          let radiusM = dict["radiusM"] as? Double else { return nil }
                    return WaynoteGeofenceSpec(
                        id: id,
                        lat: lat,
                        lng: lng,
                        radiusM: radiusM,
                        isOuterRing: dict["isOuterRing"] as? Bool ?? false
                    )
                }
                bridge.syncGeofences(list)
                result(true)
            case "updateWidget":
                let snap = WaynoteWidgetSnapshot(
                    areaName: args["areaName"] as? String ?? "Waynote",
                    subtitle: args["subtitle"] as? String ?? "",
                    accentHex: args["accentHex"] as? String ?? "#C26D4A",
                    offline: args["offline"] as? Bool ?? false,
                    updatedAtISO8601: ISO8601DateFormatter().string(from: Date())
                )
                bridge.updateWidgetSnapshot(snap)
                result(true)
            case "requestWhileUsing":
                bridge.requestWhileUsing()
                result(true)
            case "requestAlways":
                bridge.requestAlways()
                result(true)
            case "requestNotificationPermission":
                bridge.requestNotificationPermission { granted in result(granted) }
            case "showNotification":
                bridge.showLocalNotification(
                    id: args["id"] as? String ?? UUID().uuidString,
                    title: args["title"] as? String ?? "Waynote",
                    body: args["body"] as? String ?? "",
                    delaySeconds: args["delaySeconds"] as? Double ?? 0
                )
                result(true)
            case "loadState":
                result(bridge.loadStateJson())
            case "saveState":
                if let json = args["json"] as? String {
                    bridge.saveStateJson(json)
                }
                result(true)
            case "clearState":
                bridge.clearStateJson()
                result(true)
            case "openSettings":
                bridge.openAppSettings()
                result(true)
            case "getCurrentLocation":
                bridge.requestOneShotLocation { loc in
                    result(loc)
                }
            case "consumeMissedAreas":
                result(bridge.consumeMissedAreaIds())
            default:
                result(FlutterMethodNotImplemented)
            }
        }

        let eventChannel = FlutterEventChannel(
            name: "com.waynote.app/location_events",
            binaryMessenger: messenger
        )
        eventChannel.setStreamHandler(self)
        bridge.setEventSink { [weak self] payload in
            self?.eventSink?(payload)
        }
    }

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        eventSink = events
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        eventSink = nil
        return nil
    }
}
