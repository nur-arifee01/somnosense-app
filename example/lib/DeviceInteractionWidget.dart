import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mdsflutter_example/DeviceModel.dart';
import 'package:provider/provider.dart';
import 'package:mdsflutter_example/Device.dart';
import 'AppModel.dart';

class DeviceInteractionWidget extends StatefulWidget {
  final Device device;
  const DeviceInteractionWidget(this.device, {Key? key}) : super(key: key);

  @override
  State<StatefulWidget> createState() {
    return _DeviceInteractionWidgetState();
  }
}

class _DeviceInteractionWidgetState extends State<DeviceInteractionWidget> {
  late AppModel _appModel;

  @override
  void initState() {
    super.initState();
    _appModel = Provider.of<AppModel>(context, listen: false);
  }

  void _showDeviceSettingsDialog(BuildContext context, DeviceModel model) {
    model.getUartStatus();
    showDialog(
      context: context,
      builder: (ctx) {
        return ChangeNotifierProvider.value(
          value: model,
          child: Consumer<DeviceModel>(
            builder: (context, m, _) {
              return AlertDialog(
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: const BorderSide(color: Colors.black, width: 1.2),
                ),
                title: const Text(
                  "Device Settings (ตั้งค่าเซนเซอร์)",
                  style: TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.bold,
                      fontSize: 16),
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Serial: ${m.serial ?? '-'}",
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    const Divider(color: Colors.black26),
                    Text("UART Status: ${m.uartStatus}"),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => m.setUartStatus(true),
                            child: const Text("เปิด UART"),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => m.setUartStatus(false),
                            child: const Text("ปิด UART"),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text("Power Off After Reset:"),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => m.setPowerOffAfterReset(true),
                            child: const Text("เปิด (Enable)"),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => m.setPowerOffAfterReset(false),
                            child: const Text("ปิด (Disable)"),
                          ),
                        ),
                      ],
                    ),
                    if (m.settingsMessage.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        m.settingsMessage,
                        style: const TextStyle(
                            fontSize: 12, color: Colors.black87),
                      ),
                    ],
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text("ปิด",
                        style: TextStyle(color: Colors.black)),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  void _showSavedCsvDialog(BuildContext context, DeviceModel model) {
    showDialog(
      context: context,
      builder: (ctx) {
        final csvText = model.csvLogs.join("\n");
        return AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: Colors.black, width: 1.2),
          ),
          title: Text(
            "Saved Data (${model.csvRowCount} แถว)",
            style: const TextStyle(
                color: Colors.black, fontWeight: FontWeight.bold, fontSize: 16),
          ),
          content: SizedBox(
            width: double.maxFinite,
            height: 300,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F5F5),
                border: Border.all(color: Colors.black26),
                borderRadius: BorderRadius.circular(6),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  csvText,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                ),
              ),
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: () {
                model.clearCsvLogs();
                Navigator.pop(ctx);
              },
              child: const Text("ล้างข้อมูล"),
            ),
            ElevatedButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: csvText));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("คัดลอกข้อมูล CSV แล้ว")),
                );
              },
              child: const Text("คัดลอก CSV"),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("ปิด", style: TextStyle(color: Colors.black)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final Device device = widget.device;
    final DeviceModel sharedModel = _appModel.getOrCreateDeviceModel(device);
    return ChangeNotifierProvider.value(
      value: sharedModel,
      child: Consumer<DeviceModel>(
        builder: (context, model, child) {
          return Scaffold(
            appBar: AppBar(
              title: Text(
                device.name ?? "Movesense Sensor",
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              actions: [
                IconButton(
                  tooltip: "Saved CSV Data",
                  icon: const Icon(Icons.table_chart_outlined),
                  onPressed: () => _showSavedCsvDialog(context, model),
                ),
                IconButton(
                  tooltip: "Device Settings",
                  icon: const Icon(Icons.build_outlined),
                  onPressed: () => _showDeviceSettingsDialog(context, model),
                ),
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.all(12.0),
              children: <Widget>[
                _buildInfoAndBatteryCard(model),
                const SizedBox(height: 10),
                _buildAccelerometerCard(model),
                const SizedBox(height: 10),
                _buildHrCard(model),
                const SizedBox(height: 10),
                _buildEcgCard(model),
                const SizedBox(height: 10),
                _buildGyroCard(model),
                const SizedBox(height: 10),
                _buildMagnCard(model),
                const SizedBox(height: 10),
                _buildImuCard(model),
                const SizedBox(height: 10),
                _buildMultiSubscribeCard(model),
                const SizedBox(height: 10),
                _buildTempAndLedRow(model),
                const SizedBox(height: 10),
                _buildMemoryDiagnosticCard(model),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  icon: const Icon(Icons.bluetooth_disabled),
                  label: const Text("ตัดการเชื่อมต่ออุปกรณ์นี้ (Disconnect)"),
                  onPressed: () {
                    model.unsubscribeAll();
                    _appModel.disconnectFromDevice(device);
                    Navigator.pop(context);
                  },
                ),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }

  // 1 & 10. App Info + Battery Card
  Widget _buildInfoAndBatteryCard(DeviceModel model) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    "1. App Info & Battery (ข้อมูลเครื่อง & แบตเตอรี่)",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 30,
                  child: OutlinedButton(
                    onPressed: () {
                      model.fetchDeviceAndAppInfo();
                      model.getBatteryLevel();
                    },
                    child: const Text("Refresh", style: TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
            const Divider(height: 16, color: Colors.black12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Serial: ${model.serial ?? '-'}",
                          style: const TextStyle(fontSize: 13)),
                      Text("Sw Version: ${model.swVersion}",
                          style: const TextStyle(fontSize: 13)),
                      Text("App: ${model.appName} (${model.appVersion})",
                          style: const TextStyle(fontSize: 12, color: Colors.black54)),
                      Text("Company: ${model.appCompany}",
                          style: const TextStyle(fontSize: 12, color: Colors.black54)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        "BATTERY",
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            letterSpacing: 1),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        model.batteryLevel,
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // 2. Linear Acceleration + Posture Side-by-Side
  Widget _buildAccelerometerCard(DeviceModel model) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    "2. Linear Acceleration & ท่าทางปัจจุบัน",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                DropdownButton<int>(
                  value: model.accSampleRate,
                  underline: const SizedBox(),
                  style: const TextStyle(color: Colors.black, fontSize: 12),
                  items: const [13, 26, 52, 104]
                      .map((r) => DropdownMenuItem(
                            value: r,
                            child: Text("$r Hz"),
                          ))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) model.setAccSampleRate(val);
                  },
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    if (model.accelerometerSubscribed) {
                      model.unsubscribeFromAccelerometer();
                    } else {
                      model.subscribeToAccelerometer();
                    }
                  },
                  child: Text(
                    model.accelerometerSubscribed ? "Unsubscribe" : "Subscribe",
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            const Divider(height: 16, color: Colors.black12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 105,
                  child: Text(
                    model.accelerometerData.isEmpty
                        ? "x: -\ny: -\nz: -"
                        : model.accelerometerData,
                    style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13,
                        height: 1.4,
                        fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10.0),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F2F2),
                      border: Border.all(color: Colors.black87, width: 1.2),
                      borderRadius: BorderRadius.circular(8.0),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "ท่าทางปัจจุบัน (Real-time):",
                          style: TextStyle(fontSize: 11, color: Colors.black54),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          model.posture.isEmpty
                              ? "กด Subscribe เพื่อดูท่าทาง"
                              : model.posture,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // 5. Heart Rate & R-R Interval
  Widget _buildHrCard(DeviceModel model) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    "3. Heart Rate & ระยะห่างการเต้นหัวใจ (R-R)",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    if (model.hrSubscribed) {
                      model.unsubscribeFromHr();
                    } else {
                      model.subscribeToHr();
                    }
                  },
                  child: Text(
                    model.hrSubscribed ? "Unsubscribe" : "Subscribe",
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            const Divider(height: 16, color: Colors.black12),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.black26),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("อัตราการเต้นหัวใจ (HR)",
                            style: TextStyle(fontSize: 11, color: Colors.black54)),
                        const SizedBox(height: 4),
                        Text(
                          model.hrData.isEmpty ? "- bpm" : model.hrData,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F2F2),
                      border: Border.all(color: Colors.black87, width: 1.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("ระยะห่างการเต้น (R-R Interval)",
                            style: TextStyle(fontSize: 11, color: Colors.black54)),
                        const SizedBox(height: 4),
                        Text(
                          model.rrIntervalData.isEmpty
                              ? "- ms"
                              : model.rrIntervalData,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // 9. ECG Card with Real-time Waveform
  Widget _buildEcgCard(DeviceModel model) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    "4. ECG (กราฟคลื่นไฟฟ้าหัวใจ)",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                DropdownButton<int>(
                  value: model.ecgSampleRate,
                  underline: const SizedBox(),
                  style: const TextStyle(color: Colors.black, fontSize: 12),
                  items: const [125, 128, 200, 250, 512]
                      .map((r) => DropdownMenuItem(
                            value: r,
                            child: Text("$r Hz"),
                          ))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) model.setEcgSampleRate(val);
                  },
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    if (model.ecgSubscribed) {
                      model.unsubscribeFromEcg();
                    } else {
                      model.subscribeToEcg();
                    }
                  },
                  child: Text(
                    model.ecgSubscribed ? "Unsubscribe" : "Subscribe",
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            const Divider(height: 16, color: Colors.black12),
            Text(
              model.ecgStatus.isEmpty
                  ? "กด Subscribe เพื่อแสดงกราฟคลื่นไฟฟ้าหัวใจ (ECG)"
                  : model.ecgStatus,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 8),
            Container(
              height: 110,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.black87),
                borderRadius: BorderRadius.circular(6),
              ),
              child: CustomPaint(
                painter: _EcgWaveformPainter(model.ecgSamples),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 6. Angular Velocity (Gyroscope)
  Widget _buildGyroCard(DeviceModel model) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "5. Angular Velocity (Gyroscope - การหมุนตัว)",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    model.gyroData.isEmpty ? "x: -\ny: -\nz: -" : model.gyroData,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                  ),
                ],
              ),
            ),
            ElevatedButton(
              onPressed: () {
                if (model.gyroSubscribed) {
                  model.unsubscribeFromGyro();
                } else {
                  model.subscribeToGyro();
                }
              },
              child: Text(
                model.gyroSubscribed ? "Unsubscribe" : "Subscribe",
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 7. Magnetic Field (Magnetometer)
  Widget _buildMagnCard(DeviceModel model) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "6. Magnetic Field (Magnetometer - สนามแม่เหล็ก)",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    model.magnData.isEmpty ? "x: -\ny: -\nz: -" : model.magnData,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                  ),
                ],
              ),
            ),
            ElevatedButton(
              onPressed: () {
                if (model.magnSubscribed) {
                  model.unsubscribeFromMagn();
                } else {
                  model.subscribeToMagn();
                }
              },
              child: Text(
                model.magnSubscribed ? "Unsubscribe" : "Subscribe",
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 11. IMU (IMU6 / IMU9)
  Widget _buildImuCard(DeviceModel model) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    "7. IMU (รวมเซนเซอร์ IMU6 / IMU9)",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: const Text("IMU6", style: TextStyle(fontSize: 11)),
                  selected: model.imuMode == "IMU6",
                  selectedColor: Colors.black,
                  labelStyle: TextStyle(
                      color: model.imuMode == "IMU6" ? Colors.white : Colors.black),
                  onSelected: (_) => model.setImuMode("IMU6"),
                ),
                const SizedBox(width: 4),
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: const Text("IMU9", style: TextStyle(fontSize: 11)),
                  selected: model.imuMode == "IMU9",
                  selectedColor: Colors.black,
                  labelStyle: TextStyle(
                      color: model.imuMode == "IMU9" ? Colors.white : Colors.black),
                  onSelected: (_) => model.setImuMode("IMU9"),
                ),
                const SizedBox(width: 6),
                ElevatedButton(
                  onPressed: () {
                    if (model.imuSubscribed) {
                      model.unsubscribeFromImu();
                    } else {
                      model.subscribeToImu();
                    }
                  },
                  child: Text(
                    model.imuSubscribed ? "Unsubscribe" : "Subscribe",
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            const Divider(height: 14, color: Colors.black12),
            Text("Acc:  ${model.imuAccData.isEmpty ? '-' : model.imuAccData}",
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
            const SizedBox(height: 4),
            Text("Gyro: ${model.imuGyroData.isEmpty ? '-' : model.imuGyroData}",
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
            if (model.imuMode == "IMU9") ...[
              const SizedBox(height: 4),
              Text("Magn: ${model.imuMagnData.isEmpty ? '-' : model.imuMagnData}",
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
            ],
          ],
        ),
      ),
    );
  }

  // 8. Multi Subscription
  Widget _buildMultiSubscribeCard(DeviceModel model) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "8. Multi Subscription (ดึง Acc + Gyro + Magn พร้อมกัน)",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  SizedBox(height: 4),
                  Text(
                    "เปิดหรือปิดการรับข้อมูลทั้ง 3 แกนหลักพร้อมกันในปุ่มเดียว",
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ),
            ElevatedButton(
              onPressed: () => model.toggleMultiSubscription(),
              child: Text(
                model.multiSubscribed ? "Stop All 3" : "Start All 3",
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 3 & 4. Temperature + LED Row
  Widget _buildTempAndLedRow(DeviceModel model) {
    return Row(
      children: [
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "9. Temperature",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    model.temperature.isEmpty ? "- °C" : model.temperature,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => model.getTemperature(),
                      child: const Text("อ่านอุณหภูมิ (Get)"),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "10. LED Control",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    model.ledStatus ? "สถานะ: เปิดไฟ (ON)" : "สถานะ: ปิดไฟ (OFF)",
                    style: const TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => model.switchLed(),
                      child: Text(model.ledStatus ? "สั่งปิด LED" : "สั่งเปิด LED"),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // 12. Memory Diagnostic
  Widget _buildMemoryDiagnosticCard(DeviceModel model) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    "11. Memory Diagnostic (ตรวจสอบหน่วยความจำ)",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => model.getMemoryDiagnostic(),
                  child: const Text("Run Diagnostic",
                      style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            if (model.memoryDiagnostic.isNotEmpty) ...[
              const Divider(height: 14, color: Colors.black12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F5F5),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  model.memoryDiagnostic,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EcgWaveformPainter extends CustomPainter {
  final List<double> samples;
  _EcgWaveformPainter(this.samples);

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = const Color(0xFFEAEAEA)
      ..strokeWidth = 1.0;

    for (double y = 0; y <= size.height; y += size.height / 4) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    for (double x = 0; x <= size.width; x += size.width / 8) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }

    if (samples.length < 2) return;

    double minVal = samples.first;
    double maxVal = samples.first;
    for (final v in samples) {
      if (v < minVal) minVal = v;
      if (v > maxVal) maxVal = v;
    }
    double range = maxVal - minVal;
    if (range < 100) range = 100;

    final linePaint = Paint()
      ..color = Colors.black
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;

    final path = Path();
    for (int i = 0; i < samples.length; i++) {
      final double x = (i / (samples.length - 1)) * size.width;
      final double normalized = (samples[i] - minVal) / range;
      final double y =
          size.height - (normalized * (size.height - 16.0)) - 8.0;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant _EcgWaveformPainter oldDelegate) => true;
}
