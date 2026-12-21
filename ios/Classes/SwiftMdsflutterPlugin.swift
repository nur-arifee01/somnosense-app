import Flutter
import UIKit
import CoreBluetooth

public class SwiftMdsflutterPlugin: NSObject, FlutterPlugin, CBCentralManagerDelegate {
    private var centralManager: CBCentralManager!
    private let mds = MdsService()
    private var subscriptions: Dictionary<Int, String> = [:]
    private static var channel: FlutterMethodChannel? = nil
    private var peripheralDict: Dictionary<String, CBPeripheral> = [:]

    override init() {
        super.init()
        // Create central manager so that we can receive BLE connection events
        self.centralManager = CBCentralManager(delegate: self, queue: nil)
        self.mds.onConnectionError = { address, error in
            guard let addr = address else { return }
            SwiftMdsflutterPlugin.invokeOnMain(
                "onConnectionError",
                arguments: ["address": addr, "error": error]
            )
        }
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        channel = FlutterMethodChannel(name: "mdsflutter", binaryMessenger: registrar.messenger())
        let instance = SwiftMdsflutterPlugin()
        registrar.addMethodCallDelegate(instance, channel: channel!)
        registrar.addApplicationDelegate(instance)
    }

    public func applicationWillTerminate(_ application: UIApplication) {
        self.mds.shutdown()
    }

    private static func invokeOnMain(_ method: String, arguments: Any?) {
        if Thread.isMainThread {
            channel?.invokeMethod(method, arguments: arguments)
        } else {
            DispatchQueue.main.async {
                channel?.invokeMethod(method, arguments: arguments)
            }
        }
    }

    // Called when BLE connection succeeded
    public func centralManager(_ central: CBCentralManager,
                               didConnect peripheral: CBPeripheral) {
        SwiftMdsflutterPlugin.invokeOnMain(
            "onBleConnected",
            arguments: peripheral.identifier.uuidString
        )
    }

    public func centralManager(_ central: CBCentralManager,
                               didFailToConnect peripheral: CBPeripheral,
                               error: Error?) {
        let message = error?.localizedDescription ?? "BLE connection failed"
        SwiftMdsflutterPlugin.invokeOnMain(
            "onConnectionError",
            arguments: [
                "address": peripheral.identifier.uuidString,
                "error": message
            ]
        )
    }

    // Called when the central manager's state is updated
    public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn, .poweredOff, .resetting, .unauthorized, .unsupported, .unknown:
            break
        @unknown default:
            print("SwiftMdsflutterPlugin: Unknown central manager state")
        }
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "startScan":
            self.mds.startScan({ device in
                self.handleScannedDevice(device: device)
            }, {})
            result(nil)

        case "stopScan":
            self.mds.stopScan()
            result(nil)

        case "connect":
            guard let myArgs = call.arguments as? [String: Any],
                  let address = myArgs["address"] as? String,
                  let peripheralId = UUID(uuidString: address)
            else {
                result(FlutterError(
                    code: "-1",
                    message: "iOS could not extract valid UUID in method: (connect)",
                    details: nil
                ))
                return
            }
            self.mds.connectDevice(address)
            // Connect this central manager to the peripheral so we get BLE connection events
            if let previouslyConnected = centralManager
                .retrievePeripherals(withIdentifiers: [peripheralId])
                .first
            {
                peripheralDict[address] = previouslyConnected
                if centralManager.state == .poweredOn {
                    self.centralManager.connect(previouslyConnected, options: nil)
                }
            }
            result("Params received on iOS = \(address)")

        case "disconnect":
            guard let myArgs = call.arguments as? [String: Any],
                  let address = myArgs["address"] as? String
            else {
                result(FlutterError(
                    code: "-1",
                    message: "iOS could not extract flutter arguments in method: (disconnect)",
                    details: nil
                ))
                return
            }
            self.mds.disconnectDevice(address)
            if let peripheral = peripheralDict.removeValue(forKey: address),
               centralManager.state == .poweredOn
            {
                self.centralManager.cancelPeripheralConnection(peripheral)
            }
            result("Params received on iOS = \(address)")

        case "get", "put", "post", "del":
            self.handleRequest(call: call, result: result, callName: call.method)

        case "subscribe":
            guard let myArgs = call.arguments as? [String: Any],
                  let uri = myArgs["uri"] as? String,
                  let contract = myArgs["contract"] as? String,
                  let requestId = myArgs["requestId"] as? Int,
                  let subscriptionId = myArgs["subscriptionId"] as? Int
            else {
                result(FlutterError(
                    code: "-1",
                    message: "iOS could not extract flutter arguments in method: (subscribe)",
                    details: nil
                ))
                return
            }
            guard let params = self.convertToDictionary(text: contract) else {
                result(FlutterError(code: "-1", message: "invalid contract.", details: nil))
                return
            }
            self.subscriptions[subscriptionId] = uri
            result("Params received on iOS")
            mds.subscribe(uri, params, { data, code in
                self.handleResponse(data: data, code: code, requestId: requestId)
            }, { data in
                var notification = Notification()
                notification.data = data
                notification.subscriptionID = Int32(subscriptionId)
                guard let binaryData = try? notification.serializedData() else {
                    print("SwiftMdsflutterPlugin: Failed to serialize Notification")
                    return
                }
                SwiftMdsflutterPlugin.invokeOnMain(
                    "onNotification",
                    arguments: FlutterStandardTypedData(bytes: binaryData)
                )
            }, { error, code in
                var notifyError = NotificationError()
                notifyError.error = error
                notifyError.statusCode = Int32(code)
                notifyError.subscriptionID = Int32(subscriptionId)
                DispatchQueue.main.async {
                    self.subscriptions.removeValue(forKey: subscriptionId)
                }
                guard let binaryData = try? notifyError.serializedData() else {
                    print("SwiftMdsflutterPlugin: Failed to serialize NotificationError")
                    return
                }
                SwiftMdsflutterPlugin.invokeOnMain(
                    "onNotificationError",
                    arguments: FlutterStandardTypedData(bytes: binaryData)
                )
            })

        case "unsubscribe":
            guard let myArgs = call.arguments as? [String: Any],
                  let subscriptionId = myArgs["subscriptionId"] as? Int
            else {
                result(FlutterError(
                    code: "-1",
                    message: "iOS could not cast flutter arguments in method: (unsubscribe)",
                    details: call.arguments
                ))
                return
            }
            if let uri = self.subscriptions.removeValue(forKey: subscriptionId) {
                self.mds.unsubscribe(uri)
                result("Params received on iOS")
            } else {
                result("Subscription not present anymore")
            }

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func handleRequest(call: FlutterMethodCall, result: @escaping FlutterResult, callName: String) {
        guard let myArgs = call.arguments as? [String: Any],
              let uri = myArgs["uri"] as? String,
              let contract = myArgs["contract"] as? String,
              let requestId = myArgs["requestId"] as? Int
        else {
            result(FlutterError(
                code: "-1",
                message: "iOS could not extract flutter arguments in method: (\(callName))",
                details: nil
            ))
            return
        }
        guard let params = self.convertToDictionary(text: contract) else {
            result(FlutterError(code: "-1", message: "invalid contract.", details: nil))
            return
        }
        result("Params received on iOS")

        switch callName {
        case "get":
            self.mds.get(uri, params, { data, code in
                self.handleResponse(data: data, code: code, requestId: requestId)
            }, { error, code in
                self.handleResponseError(error: error, code: code, requestId: requestId)
            })
        case "put":
            self.mds.put(uri, params, { data, code in
                self.handleResponse(data: data, code: code, requestId: requestId)
            }, { error, code in
                self.handleResponseError(error: error, code: code, requestId: requestId)
            })
        case "post":
            self.mds.post(uri, params, { data, code in
                self.handleResponse(data: data, code: code, requestId: requestId)
            }, { error, code in
                self.handleResponseError(error: error, code: code, requestId: requestId)
            })
        case "del":
            self.mds.del(uri, params, { data, code in
                self.handleResponse(data: data, code: code, requestId: requestId)
            }, { error, code in
                self.handleResponseError(error: error, code: code, requestId: requestId)
            })
        default:
            break
        }
    }

    private func handleResponse(data: String, code: Int, requestId: Int) {
        var reqResult = RequestResult()
        reqResult.data = data
        reqResult.statusCode = Int32(code)
        reqResult.requestID = Int32(requestId)
        guard let binaryData = try? reqResult.serializedData() else {
            print("SwiftMdsflutterPlugin: Failed to serialize RequestResult")
            return
        }
        SwiftMdsflutterPlugin.invokeOnMain(
            "onRequestResult",
            arguments: FlutterStandardTypedData(bytes: binaryData)
        )
    }

    private func handleResponseError(error: String, code: Int, requestId: Int) {
        var reqResult = RequestError()
        reqResult.requestID = Int32(requestId)
        reqResult.statusCode = Int32(code)
        reqResult.error = error
        guard let binaryData = try? reqResult.serializedData() else {
            print("SwiftMdsflutterPlugin: Failed to serialize RequestError")
            return
        }
        SwiftMdsflutterPlugin.invokeOnMain(
            "onRequestError",
            arguments: FlutterStandardTypedData(bytes: binaryData)
        )
    }

    private func handleScannedDevice(device: MovesenseDevice) {
        let deviceSend = ["name": device.localName, "address": device.uuid.uuidString]
        SwiftMdsflutterPlugin.invokeOnMain("onNewScannedDevice", arguments: deviceSend)
    }

    func convertToDictionary(text: String) -> [String: Any]? {
        if let data = text.data(using: .utf8) {
            do {
                return try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any]
            } catch {
                print("Could not parse contract json for request: \(error.localizedDescription)")
            }
        }
        return nil
    }
}
