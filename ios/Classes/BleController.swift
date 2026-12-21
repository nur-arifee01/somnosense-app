import Foundation
import UIKit
import CoreBluetooth

final class BleController: NSObject, CBCentralManagerDelegate {
    static let SCAN_TIMEOUT = 60.0
    let MOVESENSE_SERVICES = [
        CBUUID(string: "61353090-8231-49cc-b57a-886370740041"),
        CBUUID(string: "0000FDF3-0000-1000-8000-00805F9B34FB")
    ]

    private var centralManager: CBCentralManager?
    private var scanTimer: Timer?
    private var knownDevices = Dictionary<UUID, String>() // Map UUID to Serial
    var bleOnOff: ((Bool) -> ())?
    private var addDeviceCallback: (MovesenseDevice) -> () = { _ in }
    private var pendingScan = false
    private var pendingScanReady: (() -> ())?

    override init() {
        super.init()
        self.centralManager = CBCentralManager(delegate: self, queue: nil, options: nil)
    }

    private func isKnown(uuid: UUID) -> Bool {
        return self.knownDevices.contains { elem in
            elem.key == uuid
        }
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOff:
            self.bleOnOff?(false)
        case .poweredOn:
            self.bleOnOff?(true)
            self.retrieveFromSystem()
            if self.pendingScan {
                let readyCb = self.pendingScanReady ?? {}
                self.pendingScan = false
                self.pendingScanReady = nil
                self.beginScanNow(scanReady: readyCb)
            }
        default:
            break
        }
    }

    func centralManager(_ central: CBCentralManager,
                        didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any],
                        rssi RSSI: NSNumber) {
        let uuid = peripheral.identifier
        let advName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let localName = (advName?.isEmpty == false ? advName : peripheral.name) ?? ""

        if !localName.isEmpty {
            let serial = self.parseSerial(localName)
            self.knownDevices[uuid] = serial
            let device = MovesenseDevice(
                uuid: uuid,
                localName: localName,
                serial: serial,
                info: nil,
                linkStatus: false
            )
            self.addDeviceCallback(device)
        }
    }

    func startScan(deviceFound: @escaping (MovesenseDevice) -> (), scanReady: @escaping () -> ()) {
        self.addDeviceCallback = deviceFound

        guard let central = self.centralManager else { return }
        if central.isScanning {
            return
        }

        if central.state != .poweredOn {
            self.pendingScan = true
            self.pendingScanReady = scanReady
            return
        }

        self.beginScanNow(scanReady: scanReady)
    }

    private func beginScanNow(scanReady: @escaping () -> ()) {
        guard let central = self.centralManager, central.state == .poweredOn else {
            return
        }

        central.scanForPeripherals(
            withServices: MOVESENSE_SERVICES,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
        )

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.scanTimer?.invalidate()
            self.scanTimer = Timer.scheduledTimer(
                withTimeInterval: BleController.SCAN_TIMEOUT,
                repeats: false
            ) { [weak self] _ in
                self?.stopScan()
                scanReady()
            }
        }

        self.retrieveFromSystem()
    }

    func stopScan() {
        self.pendingScan = false
        self.pendingScanReady = nil

        DispatchQueue.main.async { [weak self] in
            self?.scanTimer?.invalidate()
            self?.scanTimer = nil
        }

        guard let central = self.centralManager, central.isScanning else {
            return
        }

        if central.state == .poweredOn {
            central.stopScan()
        }
    }

    private func parseSerial(_ localName: String) -> String {
        guard localName.count >= 12 else {
            return localName
        }
        let idx = localName.index(localName.endIndex, offsetBy: -12)
        return String(localName[idx...])
    }

    func retrieveFromSystem() {
        guard let central = self.centralManager, central.state == .poweredOn else {
            return
        }
        let connected = central.retrieveConnectedPeripherals(withServices: MOVESENSE_SERVICES)
        for peripheral in connected {
            let uuid = peripheral.identifier
            let localName = peripheral.name ?? "Movesense"
            let serial = self.parseSerial(localName)
            let device = MovesenseDevice(
                uuid: uuid,
                localName: localName,
                serial: serial,
                info: nil,
                linkStatus: true
            )
            self.addDeviceCallback(device)
            self.knownDevices[uuid] = serial
        }
    }
}
