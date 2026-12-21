import Foundation
import Movesense

/// The main class for using the services from Movesense devices.
/// This class offers a way to enumerate the devices and receive connected/disconnected
/// callbacks when the devices become available.
final public class MdsService: NSObject, MDSConnectivityServiceDelegate {
    internal var mds: MDSWrapper!
    private var devices = Dictionary<String, MovesenseDevice>()
    private var bleController: BleController!
    private var lastConnectingAddress: String?
    public var onConnectionError: ((String?, String) -> ())?

    public override init() {
        super.init()
        self.mds = MDSWrapper()
        self.mds.delegate = self
        self.bleController = BleController()
    }

    public func didFailToConnectWithError(_ error: Error?) {
        // Note: Movesense SDK may pass a null pointer here; do not dereference `error`.
        self.onConnectionError?(self.lastConnectingAddress, "Failed to connect to Movesense device")
    }

    public func shutdown() {
        self.mds?.deactivate()
    }

    /// Start looking for Movesense devices
    public func startScan(_ deviceFound: @escaping (MovesenseDevice) -> (),
                          _ scanCompleted: @escaping () -> ()) {
        self.bleController.startScan(deviceFound: { device in
            self.devices[device.serial] = device
            deviceFound(device)
        }, scanReady: {
            scanCompleted()
        })
    }

    /// Stop looking for Movesense devices
    public func stopScan() {
        self.bleController.stopScan()
    }

    /// Establish a connection to the specific Movesense device
    public func connectDevice(_ address: String) {
        guard let uuid = UUID(uuidString: address) else {
            self.onConnectionError?(address, "Invalid Movesense UUID: \(address)")
            return
        }
        self.lastConnectingAddress = address
        self.bleController.stopScan()
        self.mds.connectPeripheral(with: uuid)
    }

    /// Disconnect specific Movesense device
    public func disconnectDevice(_ address: String) {
        guard let uuid = UUID(uuidString: address) else { return }
        self.mds.disconnectPeripheral(with: uuid)
    }

    /// Subscribe to a specified resource
    public func subscribe(_ uri: String,
                          _ parameters: Dictionary<String, Any>,
                          _ completionCb: @escaping (String, Int) -> (),
                          _ onNotify: @escaping (String) -> (),
                          _ onError: @escaping (String, Int) -> ()) {
        self.mds.doSubscribe(
            uri,
            contract: parameters,
            response: { response in
                if response.statusCode < 300 {
                    completionCb(self.convertResponse(response), response.statusCode)
                } else {
                    let msg = (response.header["Reason"] as? String)
                        ?? (response.header["Uri"] as? String)
                        ?? "MDS subscribe error (\(response.statusCode))"
                    onError(msg, response.statusCode)
                }
            },
            onEvent: { event in
                onNotify(self.convertEvent(event))
            }
        )
    }

    /// Unsubscribe from a specified resource. Must have been subscribed before.
    public func unsubscribe(_ uri: String) {
        self.mds.doUnsubscribe(uri)
    }

    public func put(_ uri: String,
                    _ parameters: Dictionary<String, Any>,
                    _ completionCb: @escaping (String, Int) -> (),
                    _ errorCb: @escaping (String, Int) -> ()) {
        self.mds.doPut(uri, contract: parameters) { response in
            if response.statusCode < 300 {
                completionCb(self.convertResponse(response), response.statusCode)
            } else {
                let msg = (response.header["Reason"] as? String)
                    ?? "MDS PUT error (\(response.statusCode))"
                errorCb(msg, response.statusCode)
            }
        }
    }

    public func get(_ uri: String,
                    _ parameters: Dictionary<String, Any>,
                    _ completionCb: @escaping (String, Int) -> (),
                    _ errorCb: @escaping (String, Int) -> ()) {
        self.mds.doGet(uri, contract: parameters) { response in
            if response.statusCode < 300 {
                completionCb(self.convertResponse(response), response.statusCode)
            } else {
                let msg = (response.header["Reason"] as? String)
                    ?? "MDS GET error (\(response.statusCode))"
                errorCb(msg, response.statusCode)
            }
        }
    }

    public func post(_ uri: String,
                     _ parameters: Dictionary<String, Any>,
                     _ completionCb: @escaping (String, Int) -> (),
                     _ errorCb: @escaping (String, Int) -> ()) {
        self.mds.doPost(uri, contract: parameters) { response in
            if response.statusCode < 300 {
                completionCb(self.convertResponse(response), response.statusCode)
            } else {
                let msg = (response.header["Reason"] as? String)
                    ?? "MDS POST error (\(response.statusCode))"
                errorCb(msg, response.statusCode)
            }
        }
    }

    public func del(_ uri: String,
                    _ parameters: Dictionary<String, Any>,
                    _ completionCb: @escaping (String, Int) -> (),
                    _ errorCb: @escaping (String, Int) -> ()) {
        self.mds.doDelete(uri, contract: parameters) { response in
            if response.statusCode < 300 {
                completionCb(self.convertResponse(response), response.statusCode)
            } else {
                let msg = (response.header["Reason"] as? String)
                    ?? "MDS DELETE error (\(response.statusCode))"
                errorCb(msg, response.statusCode)
            }
        }
    }

    private func convertResponse(_ response: MDSResponse) -> String {
        return self.convertBodyData(response.bodyData)
    }

    private func convertEvent(_ event: MDSEvent) -> String {
        return self.convertBodyData(event.bodyData)
    }

    private func convertBodyData(_ data: Data) -> String {
        guard !data.isEmpty else { return "" }
        do {
            let jsonObj = try JSONSerialization.jsonObject(with: data, options: [])
            if JSONSerialization.isValidJSONObject(jsonObj) {
                let jsonData = try JSONSerialization.data(withJSONObject: jsonObj, options: [])
                if let jsonString = String(data: jsonData, encoding: .utf8) {
                    return jsonString
                }
            }
        } catch {
            // Fall back to raw UTF-8 string if non-JSON
        }
        return String(data: data, encoding: .utf8) ?? ""
    }
}

public struct MovesenseDeviceInfo {
    public var hw: String
    public var sw: String
    public var manufacturerName: String
    public var productName: String
    public var variant: String
    public var serial: String
}

public struct MovesenseDevice {
    public var uuid: UUID
    public var localName: String
    public var serial: String // Must be unique among all devices
    public var bleStatus: Bool
    public var mdsConnected: Bool = false
    public var deviceInfo: MovesenseDeviceInfo?

    init(uuid: UUID, localName: String, serial: String,
         info: MovesenseDeviceInfo?, linkStatus: Bool) {
        self.uuid = uuid
        self.localName = localName
        self.serial = serial
        self.bleStatus = linkStatus
        self.deviceInfo = info
    }
}
