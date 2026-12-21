import 'package:flutter/material.dart';
import 'package:mdsflutter_example/AppModel.dart';
import 'package:mdsflutter_example/Device.dart';
import 'package:mdsflutter_example/DeviceModel.dart';
import 'package:provider/provider.dart';

class MultiDeviceWidget extends StatefulWidget {
  final List<Device> devices;
  const MultiDeviceWidget({Key? key, required this.devices}) : super(key: key);

  @override
  State<MultiDeviceWidget> createState() => _MultiDeviceWidgetState();
}

class _MultiDeviceWidgetState extends State<MultiDeviceWidget> {
  DeviceModel? _model1;
  DeviceModel? _model2;

  @override
  void initState() {
    super.initState();
    final appModel = Provider.of<AppModel>(context, listen: false);
    if (widget.devices.isNotEmpty) {
      _model1 = appModel.getOrCreateDeviceModel(widget.devices[0]);
      _model1!.addListener(_onModelChanged);
    }
    if (widget.devices.length > 1) {
      _model2 = appModel.getOrCreateDeviceModel(widget.devices[1]);
      _model2!.addListener(_onModelChanged);
    }
  }

  void _onModelChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _model1?.removeListener(_onModelChanged);
    _model2?.removeListener(_onModelChanged);
    super.dispose();
  }

  bool get _accBothActive =>
      (_model1?.accelerometerSubscribed ?? false) ||
      (_model2?.accelerometerSubscribed ?? false);

  bool get _hrBothActive =>
      (_model1?.hrSubscribed ?? false) || (_model2?.hrSubscribed ?? false);

  bool get _gyroBothActive =>
      (_model1?.gyroSubscribed ?? false) || (_model2?.gyroSubscribed ?? false);

  bool get _magnBothActive =>
      (_model1?.magnSubscribed ?? false) || (_model2?.magnSubscribed ?? false);

  void _toggleAccBoth() {
    if (_accBothActive) {
      _model1?.unsubscribeFromAccelerometer();
      _model2?.unsubscribeFromAccelerometer();
    } else {
      _model1?.subscribeToAccelerometer();
      _model2?.subscribeToAccelerometer();
    }
  }

  void _toggleHrBoth() {
    if (_hrBothActive) {
      _model1?.unsubscribeFromHr();
      _model2?.unsubscribeFromHr();
    } else {
      _model1?.subscribeToHr();
      _model2?.subscribeToHr();
    }
  }

  void _toggleGyroBoth() {
    if (_gyroBothActive) {
      _model1?.unsubscribeFromGyro();
      _model2?.unsubscribeFromGyro();
    } else {
      _model1?.subscribeToGyro();
      _model2?.subscribeToGyro();
    }
  }

  void _toggleMagnBoth() {
    if (_magnBothActive) {
      _model1?.unsubscribeFromMagn();
      _model2?.unsubscribeFromMagn();
    } else {
      _model1?.subscribeToMagn();
      _model2?.subscribeToMagn();
    }
  }

  void _readTempAndBatteryBoth() {
    _model1?.getTemperature();
    _model1?.getBatteryLevel();
    _model2?.getTemperature();
    _model2?.getBatteryLevel();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Multi Connection (2 อุปกรณ์พร้อมกัน)",
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12.0),
        children: [
          _buildDevicesHeader(),
          const SizedBox(height: 10),
          _buildComparisonSection(
            title: "1. Linear Acceleration & ท่าทางปัจจุบัน",
            isActive: _accBothActive,
            onToggle: _toggleAccBoth,
            leftChild: _buildAccColumn(_model1),
            rightChild: _buildAccColumn(_model2),
          ),
          const SizedBox(height: 10),
          _buildComparisonSection(
            title: "2. Heart Rate & ระยะห่างการเต้น (R-R)",
            isActive: _hrBothActive,
            onToggle: _toggleHrBoth,
            leftChild: _buildHrColumn(_model1),
            rightChild: _buildHrColumn(_model2),
          ),
          const SizedBox(height: 10),
          _buildComparisonSection(
            title: "3. Angular Velocity (Gyroscope)",
            isActive: _gyroBothActive,
            onToggle: _toggleGyroBoth,
            leftChild: Text(
              _model1 == null
                  ? "ไม่ได้เชื่อมต่อ"
                  : (_model1!.gyroData.isEmpty
                      ? "x: -\ny: -\nz: -"
                      : _model1!.gyroData),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
            rightChild: Text(
              _model2 == null
                  ? "รอเชื่อมเครื่องที่ 2"
                  : (_model2!.gyroData.isEmpty
                      ? "x: -\ny: -\nz: -"
                      : _model2!.gyroData),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
          const SizedBox(height: 10),
          _buildComparisonSection(
            title: "4. Magnetic Field (Magnetometer)",
            isActive: _magnBothActive,
            onToggle: _toggleMagnBoth,
            leftChild: Text(
              _model1 == null
                  ? "ไม่ได้เชื่อมต่อ"
                  : (_model1!.magnData.isEmpty
                      ? "x: -\ny: -\nz: -"
                      : _model1!.magnData),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
            rightChild: Text(
              _model2 == null
                  ? "รอเชื่อมเครื่องที่ 2"
                  : (_model2!.magnData.isEmpty
                      ? "x: -\ny: -\nz: -"
                      : _model2!.magnData),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
          const SizedBox(height: 10),
          _buildTempBatteryLedCard(),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildDevicesHeader() {
    return Row(
      children: [
        Expanded(
          child: _buildDeviceBadge(
            index: 1,
            model: _model1,
            address: widget.devices.isNotEmpty ? widget.devices[0].address : null,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _buildDeviceBadge(
            index: 2,
            model: _model2,
            address: widget.devices.length > 1 ? widget.devices[1].address : null,
          ),
        ),
      ],
    );
  }

  Widget _buildDeviceBadge({
    required int index,
    required DeviceModel? model,
    required String? address,
  }) {
    final bool connected = model != null;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: connected ? Colors.black : Colors.white,
        border: Border.all(color: Colors.black, width: 1.2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "DEVICE #$index",
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: connected ? Colors.white70 : Colors.black54,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            connected ? "Serial: ${model.serial}" : "ยังไม่ได้เชื่อมเครื่องที่ $index",
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: connected ? Colors.white : Colors.black87,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            connected
                ? "${address ?? ''} | Sw: ${model.swVersion}"
                : "กลับไปหน้าสแกนเพื่อเชื่อมเพิ่มได้",
            style: TextStyle(
              fontSize: 11,
              color: connected ? Colors.white70 : Colors.black54,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComparisonSection({
    required String title,
    required bool isActive,
    required VoidCallback onToggle,
    required Widget leftChild,
    required Widget rightChild,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: onToggle,
                  child: Text(
                    isActive ? "Unsubscribe ทั้งคู่" : "Subscribe ทั้งคู่",
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            const Divider(height: 16, color: Colors.black12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9F9F9),
                      border: Border.all(color: Colors.black26),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("เครื่องที่ 1 (Device #1)",
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.black54)),
                        const SizedBox(height: 6),
                        leftChild,
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF9F9F9),
                      border: Border.all(color: Colors.black26),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("เครื่องที่ 2 (Device #2)",
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.black54)),
                        const SizedBox(height: 6),
                        rightChild,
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

  Widget _buildAccColumn(DeviceModel? model) {
    if (model == null) {
      return const Text("รอเชื่อมต่อ...", style: TextStyle(fontSize: 12));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          model.accelerometerData.isEmpty
              ? "x: -\ny: -\nz: -"
              : model.accelerometerData,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            model.posture.isEmpty ? "ท่าทาง: -" : model.posture,
            style: const TextStyle(
                color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  Widget _buildHrColumn(DeviceModel? model) {
    if (model == null) {
      return const Text("รอเชื่อมต่อ...", style: TextStyle(fontSize: 12));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "HR: ${model.hrData.isEmpty ? '-' : model.hrData}",
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
        const SizedBox(height: 4),
        Text(
          "R-R: ${model.rrIntervalData.isEmpty ? '-' : model.rrIntervalData}",
          style: const TextStyle(fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildTempBatteryLedCard() {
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
                    "5. Temperature, Battery & LED (ทั้ง 2 เครื่อง)",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _readTempAndBatteryBoth,
                  child: const Text("อ่านค่าทั้งคู่",
                      style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            const Divider(height: 16, color: Colors.black12),
            Row(
              children: [
                Expanded(child: _buildUtilCol(_model1, 1)),
                const SizedBox(width: 8),
                Expanded(child: _buildUtilCol(_model2, 2)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUtilCol(DeviceModel? model, int idx) {
    if (model == null) {
      return Text("เครื่องที่ $idx: ยังไม่ได้เชื่อมต่อ",
          style: const TextStyle(fontSize: 12, color: Colors.black54));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Temp: ${model.temperature.isEmpty ? '-' : model.temperature}",
            style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 4),
        Text("Battery: ${model.batteryLevel}",
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () => model.switchLed(),
            child: Text(model.ledStatus ? "ปิดไฟ LED #$idx" : "เปิดไฟ LED #$idx",
                style: const TextStyle(fontSize: 12)),
          ),
        ),
      ],
    );
  }
}

