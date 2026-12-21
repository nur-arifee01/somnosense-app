import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mdsflutter_example/Device.dart';
import 'package:mdsflutter_example/DeviceConnectionStatus.dart';
import 'package:mdsflutter_example/DeviceInteractionWidget.dart';
import 'package:mdsflutter_example/MultiDeviceWidget.dart';
import 'package:mdsflutter_example/AppModel.dart';
import 'package:mdsflutter_example/overnight_platform.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

class ScanWidget extends StatefulWidget {
  const ScanWidget({Key? key}) : super(key: key);

  @override
  _ScanWidgetState createState() => _ScanWidgetState();
}

class _ScanWidgetState extends State<ScanWidget> {
  late AppModel model;

  @override
  void initState() {
    super.initState();
    initPlatformState();
    model = Provider.of<AppModel>(context, listen: false);
  }

  Future<void> initPlatformState() async {
    if (!mounted || kIsWeb) return;

    final List<Permission> perms = OvernightPlatform.isIosNative
        ? <Permission>[Permission.bluetooth, Permission.notification]
        : <Permission>[
            Permission.bluetooth,
            Permission.bluetoothScan,
            Permission.bluetoothConnect,
            Permission.locationWhenInUse,
          ];
    Map<Permission, PermissionStatus> statuses = await perms.request();
    debugPrint("PermissionStatus: $statuses");
  }

  void onScanButtonPressed() {
    if (model.isScanning) {
      model.stopScan();
    } else {
      model.startScan();
    }
  }

  void _showWebSyncDialog(BuildContext context, AppModel model) {
    final controller = TextEditingController(text: model.webServerUrl);
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: Colors.black, width: 1.2),
          ),
          title: const Text(
            "ตั้งค่าเชื่อมต่อหน้าเว็บคอมพิวเตอร์ (Web Sync)",
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                model.isWebConnected
                    ? "สถานะ: เชื่อมต่อกับหน้าเว็บคอมแล้ว (Real-time)"
                    : "สถานะ: ${model.webSyncStatus}",
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              const Text(
                "URL ของ Web Server บนเครื่องคอมพิวเตอร์:",
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: controller,
                decoration: InputDecoration(
                  hintText: "http://10.200.31.42:8080",
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.wifi_find, size: 16),
                  label: const Text("ค้นหา IP คอมอัตโนมัติ (Auto-Discover)",
                      style: TextStyle(fontSize: 12)),
                  onPressed: () {
                    model.triggerWebAutoDiscovery();
                    Navigator.pop(ctx);
                  },
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("ยกเลิก", style: TextStyle(color: Colors.black54)),
            ),
            ElevatedButton(
              onPressed: () {
                model.setWebServerUrl(controller.text);
                Navigator.pop(ctx);
              },
              child: const Text("บันทึก URL"),
            ),
          ],
        );
      },
    );
  }

  Widget _buildConnectedDashboard(BuildContext context, AppModel model) {
    final connected = model.connectedDevices;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.black, width: 1.4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  "MOVESENSE SHOWCASE HUB",
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: connected.isNotEmpty ? Colors.black : const Color(0xFFE0E0E0),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  "เชื่อมต่อแล้ว: ${connected.length} เครื่อง",
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: connected.isNotEmpty ? Colors.white : Colors.black87,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => _showWebSyncDialog(context, model),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: model.isWebConnected
                    ? Colors.black
                    : const Color(0xFFF2F2F2),
                border: Border.all(color: Colors.black87, width: 1.0),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                children: [
                  Icon(
                    model.isWebConnected ? Icons.computer : Icons.sync_problem,
                    size: 15,
                    color: model.isWebConnected ? Colors.white : Colors.black87,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      model.isWebConnected
                          ? "Web Sync: เชื่อมต่อหน้าเว็บคอมแล้ว (${model.webServerUrl})"
                          : "Web Sync: ${model.webSyncStatus} (แตะเพื่อตั้งค่า IP)",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color:
                            model.isWebConnected ? Colors.white : Colors.black87,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            "• แตะ Connect ที่อุปกรณ์ด้านล่างเพื่อเชื่อมต่อ (รองรับการเชื่อมพร้อมกัน 2 เครื่อง)\n"
            "• ข้อมูลทุกอย่างที่แสดงในมือถือจะซิงค์ขึ้นหน้าเว็บคอมพิวเตอร์แบบ Real-time อัตโนมัติ",
            style: TextStyle(fontSize: 12, color: Colors.black54, height: 1.4),
          ),
          if (connected.isNotEmpty) ...[
            const Divider(height: 18, color: Colors.black26),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.sensors, size: 16),
                    label: const Text(
                      "Sensors List (12 ฟีเจอร์)",
                      style: TextStyle(fontSize: 12),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DeviceInteractionWidget(connected.first),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.compare_arrows, size: 16),
                    label: Text(
                      "Multi Connection (${connected.length}/2)",
                      style: const TextStyle(fontSize: 12),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => MultiDeviceWidget(devices: connected),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ],
          if (model.lastError.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              model.lastError,
              style: const TextStyle(fontSize: 12, color: Colors.black87),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDeviceItem(BuildContext context, Device device) {
    final bool isConnected =
        device.connectionStatus == DeviceConnectionStatus.CONNECTED;
    final bool isConnecting =
        device.connectionStatus == DeviceConnectionStatus.CONNECTING ||
            device.connectionStatus == DeviceConnectionStatus.BLE_CONNECTED;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.name?.isNotEmpty == true
                            ? device.name!
                            : "Movesense Sensor",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        "MAC: ${device.address ?? '-'}",
                        style: const TextStyle(
                            fontSize: 12, color: Colors.black54),
                      ),
                      if (device.serial != null && device.serial!.isNotEmpty)
                        Text(
                          "Serial: ${device.serial}",
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: isConnected
                        ? Colors.black
                        : (isConnecting
                            ? const Color(0xFF444444)
                            : const Color(0xFFEEEEEE)),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    device.connectionStatus.statusName,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: (isConnected || isConnecting)
                          ? Colors.white
                          : Colors.black87,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (!isConnected && !isConnecting)
                  ElevatedButton(
                    onPressed: () => model.connectToDevice(device),
                    child: const Text("เชื่อมต่อ (Connect)",
                        style: TextStyle(fontSize: 12)),
                  ),
                if (isConnecting)
                  OutlinedButton(
                    onPressed: () => model.disconnectFromDevice(device),
                    child: const Text("ยกเลิก (Cancel)",
                        style: TextStyle(fontSize: 12)),
                  ),
                if (isConnected) ...[
                  OutlinedButton(
                    onPressed: () => model.disconnectFromDevice(device),
                    child: const Text("Disconnect",
                        style: TextStyle(fontSize: 12)),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DeviceInteractionWidget(device),
                        ),
                      );
                    },
                    child: const Text("เปิดดูเซนเซอร์ (Open)",
                        style: TextStyle(fontSize: 12)),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Movesense Showcase (B&W Edition)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
      body: Consumer<AppModel>(
        builder: (context, model, child) {
          return Column(
            children: <Widget>[
              _buildConnectedDashboard(context, model),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
                child: SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton.icon(
                    icon: Icon(
                      model.isScanning ? Icons.stop : Icons.bluetooth_searching,
                      size: 18,
                    ),
                    onPressed: onScanButtonPressed,
                    label: Text(
                      model.scanButtonText,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: model.deviceList.isEmpty
                    ? const Center(
                        child: Text(
                          "กดปุ่ม 'สแกนหาอุปกรณ์ (Start Scan)' เพื่อค้นหาเซนเซอร์ Movesense",
                          style: TextStyle(fontSize: 13, color: Colors.black54),
                        ),
                      )
                    : ListView.builder(
                        itemCount: model.deviceList.length,
                        itemBuilder: (BuildContext context, int index) =>
                            _buildDeviceItem(context, model.deviceList[index]),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
