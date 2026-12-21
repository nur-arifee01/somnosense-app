import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mdsflutter_example/AppModel.dart';
import 'package:mdsflutter_example/Device.dart';
import 'package:mdsflutter_example/DeviceConnectionStatus.dart';
import 'package:mdsflutter_example/DeviceInteractionWidget.dart';
import 'package:mdsflutter_example/DeviceModel.dart';
import 'package:mdsflutter_example/MultiDeviceWidget.dart';
import 'package:mdsflutter_example/overnight_platform.dart';
import 'package:mdsflutter_example/sleep_csv_storage.dart';
import 'package:mdsflutter_example/sleep_session_model.dart';
import 'package:mdsflutter_example/somnosense_charts.dart';
import 'package:mdsflutter_example/somnosense_clinical_widgets.dart';
import 'package:mdsflutter_example/somnosense_theme.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';

class SomnoSenseShell extends StatefulWidget {
  const SomnoSenseShell({Key? key}) : super(key: key);

  @override
  State<SomnoSenseShell> createState() => _SomnoSenseShellState();
}

class _SomnoSenseShellState extends State<SomnoSenseShell>
    with WidgetsBindingObserver {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _requestBlePermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final session = Provider.of<SleepSessionModel>(context, listen: false);
      session.refreshBatteryOptimizationStatus();
      session.refreshSavedRecordings();
    }
  }

  Future<void> _requestBlePermissions() async {
    if (kIsWeb) return;
    if (OvernightPlatform.isIosNative) {
      await [
        Permission.bluetooth,
        Permission.notification,
      ].request();
      return;
    }
    await [
      Permission.bluetooth,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
      Permission.notification,
    ].request();
  }

  void _goToTab(int idx) {
    setState(() => _currentIndex = idx);
  }

  @override
  Widget build(BuildContext context) {
    final bool isNightTab = _currentIndex == 1;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isNightTab
          ? SystemUiOverlayStyle.light.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: SomnoColors.nightMid,
              systemNavigationBarIconBrightness: Brightness.light,
            )
          : SystemUiOverlayStyle.dark.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Colors.white,
              systemNavigationBarIconBrightness: Brightness.dark,
            ),
      child: Scaffold(
        backgroundColor: isNightTab ? SomnoColors.nightTop : SomnoColors.bgLight,
        body: IndexedStack(
          index: _currentIndex,
          children: [
            _ConnectDevicesTab(
              onStartRecording: () => _goToTab(1),
            ),
            _NightRecordingTab(
              onSessionCompleted: () => _goToTab(2),
            ),
            _SleepReportTab(
              onBackHome: () => _goToTab(0),
            ),
            _SettingsTab(
              onOpenReport: () => _goToTab(2),
            ),
          ],
        ),
        bottomNavigationBar: _AdaptiveBottomNav(
          currentIndex: _currentIndex,
          isDark: isNightTab,
          onTap: _goToTab,
        ),
      ),
    );
  }
}

// ============================================================================
// ADAPTIVE DAY / NIGHT BOTTOM NAVIGATION BAR (4 TABS)
// ============================================================================
class _AdaptiveBottomNav extends StatelessWidget {
  final int currentIndex;
  final bool isDark;
  final ValueChanged<int> onTap;

  const _AdaptiveBottomNav({
    required this.currentIndex,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color bgColor =
        isDark ? const Color(0xF20B1224) : const Color(0xFAFFFFFF);
    final Color borderColor =
        isDark ? const Color(0x1F94A3B8) : SomnoColors.borderLight;
    final Color activeColor = isDark ? SomnoColors.skyBright : SomnoColors.indigo;
    const Color inactiveColor = Color(0xFF94A3B8);

    const List<Map<String, dynamic>> items = [
      {"label": "หน้าหลัก", "icon": Icons.home_outlined, "activeIcon": Icons.home_rounded},
      {"label": "บันทึก", "icon": Icons.nightlight_outlined, "activeIcon": Icons.nightlight_round},
      {"label": "ผลการนอน", "icon": Icons.show_chart_rounded, "activeIcon": Icons.show_chart_rounded},
      {"label": "ตั้งค่า", "icon": Icons.settings_outlined, "activeIcon": Icons.settings_rounded},
    ];

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        border: Border(top: BorderSide(color: borderColor, width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(items.length, (i) {
              final bool selected = i == currentIndex;
              final Color color = selected ? activeColor : inactiveColor;
              return Expanded(
                child: InkWell(
                  onTap: () => onTap(i),
                  splashColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        selected
                            ? items[i]["activeIcon"] as IconData
                            : items[i]["icon"] as IconData,
                        size: 23,
                        color: color,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        items[i]["label"] as String,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// TAB 0: เชื่อมต่ออุปกรณ์ (MATCHES PHONE 1 OF SOMNOSENSE AI)
// ============================================================================
class _ConnectDevicesTab extends StatelessWidget {
  final VoidCallback onStartRecording;

  const _ConnectDevicesTab({required this.onStartRecording});

  void _openMovesenseScannerSheet(BuildContext context) {
    final appModel = Provider.of<AppModel>(context, listen: false);
    if (!appModel.isScanning && appModel.connectedDevices.isEmpty) {
      appModel.startScan();
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Consumer<AppModel>(
          builder: (context, model, _) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFCBD5E1),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "เชื่อมต่อ Movesense PSG",
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: SomnoColors.textPrimary,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                "ค้นหาสายรัดอก Movesense ผ่าน Bluetooth Low Energy",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: SomnoColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: model.isScanning
                                ? SomnoColors.crimson
                                : SomnoColors.indigo,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            if (model.isScanning) {
                              model.stopScan();
                            } else {
                              model.startScan();
                            }
                          },
                          icon: Icon(
                            model.isScanning
                                ? Icons.stop_rounded
                                : Icons.bluetooth_searching_rounded,
                            size: 16,
                          ),
                          label: Text(
                            model.isScanning ? "หยุดสแกน" : "สแกน BLE",
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (model.lastError.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFECACA)),
                        ),
                        child: Text(
                          model.lastError,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFB91C1C),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: model.deviceList.isEmpty
                          ? Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                vertical: 28,
                                horizontal: 16,
                              ),
                              decoration: BoxDecoration(
                                color: SomnoColors.bgLight,
                                borderRadius: BorderRadius.circular(16),
                                border:
                                    Border.all(color: SomnoColors.borderLight),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    model.isScanning
                                        ? Icons.radar_rounded
                                        : Icons.bluetooth_rounded,
                                    size: 32,
                                    color: SomnoColors.indigo,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    model.isScanning
                                        ? "กำลังค้นหาอุปกรณ์ Movesense รอบตัว..."
                                        : "กดปุ่ม 'สแกน BLE' เพื่อค้นหาสายรัดอก Movesense",
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: SomnoColors.textSecondary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              shrinkWrap: true,
                              itemCount: model.deviceList.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, index) {
                                final Device d = model.deviceList[index];
                                final bool isConnected = d.connectionStatus ==
                                    DeviceConnectionStatus.CONNECTED;
                                final bool isConnecting = d.connectionStatus ==
                                        DeviceConnectionStatus.CONNECTING ||
                                    d.connectionStatus ==
                                        DeviceConnectionStatus.BLE_CONNECTED;
                                return Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: SomnoColors.bgLight,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: isConnected
                                          ? const Color(0xFFA7F3D0)
                                          : SomnoColors.borderLight,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              d.name?.isNotEmpty == true
                                                  ? d.name!
                                                  : "Movesense Sensor",
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color: SomnoColors.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              "MAC: ${d.address ?? '-'}${d.serial?.isNotEmpty == true ? ' • SN: ${d.serial}' : ''}",
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: SomnoColors.textMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      if (!isConnected && !isConnecting)
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: SomnoColors.indigo,
                                            foregroundColor: Colors.white,
                                            elevation: 0,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 8,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                          onPressed: () =>
                                              model.connectToDevice(d),
                                          child: const Text(
                                            "เชื่อมต่อ",
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      if (isConnecting)
                                        OutlinedButton(
                                          onPressed: () =>
                                              model.disconnectFromDevice(d),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor:
                                                SomnoColors.amber,
                                            side: const BorderSide(
                                              color: SomnoColors.amber,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                          child: const Text(
                                            "กำลังเชื่อม...",
                                            style: TextStyle(fontSize: 11.5),
                                          ),
                                        ),
                                      if (isConnected)
                                        OutlinedButton(
                                          onPressed: () =>
                                              model.disconnectFromDevice(d),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor:
                                                SomnoColors.crimson,
                                            side: const BorderSide(
                                              color: Color(0xFFFECDD3),
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                          child: const Text(
                                            "ตัดการเชื่อมต่อ",
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<AppModel, SleepSessionModel>(
      builder: (context, appModel, session, _) {
        final List<Device> connected = appModel.connectedDevices;
        final Device? primaryDevice =
            connected.isNotEmpty ? connected.first : null;
        final DeviceModel? primaryModel = primaryDevice != null
            ? appModel.getOrCreateDeviceModel(primaryDevice)
            : null;

        final Widget content = _buildBody(
          context,
          appModel,
          session,
          primaryDevice,
          primaryModel,
        );

        if (primaryModel == null) return content;

        return AnimatedBuilder(
          animation: primaryModel,
          builder: (context, _) => _buildBody(
            context,
            appModel,
            session,
            primaryDevice,
            primaryModel,
          ),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppModel appModel,
    SleepSessionModel session,
    Device? primaryDevice,
    DeviceModel? primaryModel,
  ) {
    final bool msConnected = primaryDevice != null;
    final bool msConnecting = appModel.deviceList.any(
      (d) =>
          d.connectionStatus == DeviceConnectionStatus.CONNECTING ||
          d.connectionStatus == DeviceConnectionStatus.BLE_CONNECTED,
    );
    final int readySignals = msConnected ? 3 : 0;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "SOMNOSENSE AI • BLE 5.0",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.9,
                          color: SomnoColors.indigo,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        "เชื่อมต่ออุปกรณ์",
                        style: TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: SomnoColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () => _openMovesenseScannerSheet(context),
                  borderRadius: BorderRadius.circular(13),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: appModel.isScanning
                          ? const Color(0xFFEEF2FF)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: appModel.isScanning
                            ? SomnoColors.indigo
                            : const Color(0xFFE2E8F0),
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0A0F172A),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Icon(
                      appModel.isScanning
                          ? Icons.bluetooth_searching_rounded
                          : Icons.bluetooth_rounded,
                      size: 20,
                      color: SomnoColors.indigo,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),

            // Device Card 1: Movesense PSG (REAL BLE)
            InkWell(
              onTap: () => _openMovesenseScannerSheet(context),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: SomnoColors.lightCardDecoration(highlighted: true),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFFEEF2FF), Color(0xFFE0E7FF)],
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.monitor_heart_outlined,
                            color: SomnoColors.indigoDeep,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Flexible(
                                    child: Text(
                                      "Movesense PSG",
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: SomnoColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEEF2FF),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      "หลัก",
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: SomnoColors.indigoDeep,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                msConnected && primaryModel != null
                                    ? "ECG ${primaryModel.ecgSampleRate} Hz • IMU (${primaryDevice.serial ?? 'BLE'})"
                                    : "ECG 250 Hz • IMU 9 แกน",
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: SomnoColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _StatusBadgePill(
                          label: msConnected
                              ? "เชื่อมต่อแล้ว"
                              : (msConnecting ? "กำลังเชื่อม..." : "แตะเชื่อมต่อ"),
                          connected: msConnected,
                          pending: msConnecting,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.only(top: 9),
                      decoration: const BoxDecoration(
                        border: Border(
                          top: BorderSide(color: Color(0xFFF1F5F9)),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              "วัดคลื่นหัวใจ • การเคลื่อนไหวทรวงอก • ท่านอน",
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: SomnoColors.indigoDeep,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            msConnected && primaryModel != null
                                ? "แบต ${primaryModel.batteryLevel}"
                                : "แตะเพื่อสแกน BLE",
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: SomnoColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 11),

            // Device Card 2: Wellue O2Ring (Waiting — no mock values)
            InkWell(
              onTap: () {
                showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    title: const Text(
                      "Wellue O2Ring (SpO₂)",
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: SomnoColors.textPrimary,
                      ),
                    ),
                    content: const Text(
                      "ยังไม่ได้เชื่อมต่อแหวน Wellue O2Ring ในขณะนี้ ช่องค่า SpO₂ / ODI / AHI จะแสดงเป็นค่าว่าง (--) โดยไม่แสดงค่าสมมุติ\n\nคุณสามารถเริ่มบันทึกค่าจริงจากสายรัดอก Movesense PSG ได้ทันทีครับ",
                      style: TextStyle(
                        fontSize: 13,
                        color: SomnoColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text("เข้าใจแล้ว"),
                      ),
                    ],
                  ),
                );
              },
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: SomnoColors.lightCardDecoration(),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFFE0F2FE), Color(0xFFCFFAFE)],
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.adjust_rounded,
                            color: SomnoColors.sky,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Wellue O2Ring",
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: SomnoColors.textPrimary,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                "SpO₂ • อัตราชีพจร (1 Hz)",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: SomnoColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const _StatusBadgePill(
                          label: "รออุปกรณ์",
                          connected: false,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.only(top: 9),
                      decoration: const BoxDecoration(
                        border: Border(
                          top: BorderSide(color: Color(0xFFF1F5F9)),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Expanded(
                            child: Text(
                              "วัดระดับออกซิเจนในเลือดต่อเนื่องตลอดคืน",
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0369A1),
                              ),
                            ),
                          ),
                          SizedBox(width: 6),
                          Text(
                            "ยังไม่เชื่อมต่อแหวน",
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: SomnoColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // 4-Signal Readiness Card (3 Real Movesense + 1 Waiting O2Ring)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: SomnoColors.syncReadyGradient,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0x294F46E5)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(
                        readySignals > 0
                            ? Icons.check_rounded
                            : Icons.sensors_rounded,
                        size: 18,
                        color: readySignals > 0
                            ? const Color(0xFF059669)
                            : SomnoColors.indigo,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          msConnected
                              ? "พร้อมบันทึก 3/4 สัญญาณ (Movesense PSG)"
                              : "รอเชื่อมต่อสายรัดอก Movesense PSG",
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: readySignals > 0
                                ? const Color(0xFF065F46)
                                : SomnoColors.indigoDeep,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          "ซิงก์ < 1 วินาที",
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: SomnoColors.indigoDeep,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _SignalChip(
                          label: "ECG / อัตราเต้นหัวใจ",
                          dotColor: msConnected
                              ? SomnoColors.amber
                              : const Color(0xFFCBD5E1),
                          active: msConnected,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: _SignalChip(
                          label: "ออกซิเจน SpO₂",
                          dotColor: Color(0xFFCBD5E1),
                          active: false,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _SignalChip(
                          label: "การเคลื่อนไหวทรวงอก",
                          dotColor: msConnected
                              ? SomnoColors.teal
                              : const Color(0xFFCBD5E1),
                          active: msConnected,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _SignalChip(
                          label: "ท่านอน (IMU / ACC)",
                          dotColor: msConnected
                              ? SomnoColors.indigo
                              : const Color(0xFFCBD5E1),
                          active: msConnected,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Pre-Sleep Checklist Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: SomnoColors.lightCardDecoration(),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        size: 16,
                        color: SomnoColors.indigo,
                      ),
                      SizedBox(width: 6),
                      Text(
                        "เช็กลิสต์ก่อนเข้านอน",
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: SomnoColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 10),
                  _ChecklistRow(
                    num: "1",
                    prefix: "คาดสายรัดอก ",
                    bold: "Movesense PSG",
                    suffix: " ใต้ราวนม ให้ขั้ว ECG แนบผิวสนิท",
                  ),
                  SizedBox(height: 8),
                  _ChecklistRow(
                    num: "2",
                    prefix: "สวม ",
                    bold: "Wellue O2Ring",
                    suffix: " (หากมีอุปกรณ์) เพื่อวัดค่า SpO₂ ควบคู่กัน",
                  ),
                  SizedBox(height: 8),
                  _ChecklistRow(
                    num: "3",
                    prefix:
                        "บันทึกเป็นไฟล์ CSV ลงมือถืออัตโนมัติทุก 1 วิ (ไม่ต้องเปิดคอม/Dashboard ทิ้งไว้) — แนะนำเสียบสายชาร์จไว้ตอนนอน",
                    bold: "",
                    suffix: "",
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Pre-Sleep Signal Quality Check (4-Point Gate before 8h test)
            PreSleepSignalCheckCard(
              isBleConnected: msConnected,
              deviceModel: primaryModel,
              session: session,
            ),

            const SizedBox(height: 12),

            // Overnight 8-Hour Readiness Card (Offline CSV + Battery Opt + ECG Saver)
            _OvernightReadinessCard(
              session: session,
              batteryPercent: primaryModel?.batteryPercent ?? -1,
            ),

            const SizedBox(height: 12),

            // STOP-BANG Screening & Sleep Diary Quick Access
            StopBangAndDiaryCard(session: session),

            const SizedBox(height: 16),

            // Primary Gradient CTA Button
            InkWell(
              onTap: () {
                if (!session.isRecording) {
                  session.startRecording(
                    primaryModel,
                    patientId: session.defaultPatientId,
                  );
                }
                if (!msConnected && !session.demoRingEnabled) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        "เริ่มบันทึกไฟล์ CSV แล้ว (แตะการ์ด Movesense PSG ในหน้าหลักเพื่อเชื่อมสายรัดอกจริงได้ทุกเมื่อ)",
                      ),
                      duration: Duration(seconds: 3),
                    ),
                  );
                }
                onStartRecording();
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: double.infinity,
                height: 52,
                decoration: BoxDecoration(
                  gradient: SomnoColors.primaryCtaGradient,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x4D4338CA),
                      blurRadius: 18,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.nightlight_outlined,
                      color: Colors.white,
                      size: 19,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      session.isRecording
                          ? "กำลังบันทึกอยู่ — เปิดหน้าบันทึก"
                          : "เริ่มบันทึกการนอนข้ามคืน",
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadgePill extends StatelessWidget {
  final String label;
  final bool connected;
  final bool pending;

  const _StatusBadgePill({
    required this.label,
    required this.connected,
    this.pending = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color bg = connected
        ? const Color(0xFFECFDF5)
        : (pending ? const Color(0xFFFFFBEB) : const Color(0xFFF1F5F9));
    final Color border = connected
        ? const Color(0xFFA7F3D0)
        : (pending ? const Color(0xFFFDE68A) : const Color(0xFFE2E8F0));
    final Color dot = connected
        ? SomnoColors.emerald
        : (pending ? SomnoColors.amberBright : const Color(0xFF94A3B8));
    final Color text = connected
        ? SomnoColors.emeraldDark
        : (pending ? SomnoColors.amber : SomnoColors.textSecondary);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: text,
            ),
          ),
        ],
      ),
    );
  }
}

class _SignalChip extends StatelessWidget {
  final String label;
  final Color dotColor;
  final bool active;

  const _SignalChip({
    required this.label,
    required this.dotColor,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: active ? 0.92 : 0.65),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0x120F172A)),
      ),
      child: Row(
        children: [
          Container(
            width: 6.5,
            height: 6.5,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: active ? const Color(0xFF1E293B) : SomnoColors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChecklistRow extends StatelessWidget {
  final String num;
  final String prefix;
  final String bold;
  final String suffix;

  const _ChecklistRow({
    required this.num,
    required this.prefix,
    required this.bold,
    required this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 19,
          height: 19,
          margin: const EdgeInsets.only(top: 1),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(6),
          ),
          alignment: Alignment.center,
          child: Text(
            num,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: SomnoColors.indigo,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(
                fontSize: 12,
                color: SomnoColors.textSecondary,
                height: 1.4,
              ),
              children: [
                TextSpan(text: prefix),
                if (bold.isNotEmpty)
                  TextSpan(
                    text: bold,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: SomnoColors.textPrimary,
                    ),
                  ),
                TextSpan(text: suffix),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// TAB 1: กำลังบันทึกการนอน (ADAPTIVE NIGHT MODE — MATCHES PHONE 2)
// ============================================================================
class _NightRecordingTab extends StatefulWidget {
  final VoidCallback onSessionCompleted;

  const _NightRecordingTab({required this.onSessionCompleted});

  @override
  State<_NightRecordingTab> createState() => _NightRecordingTabState();
}

class _NightRecordingTabState extends State<_NightRecordingTab> {
  // 0 = ECG Live (Movesense), 1 = HR Trend (Movesense), 2 = Chest ACC (Movesense)
  int _chartMode = 0;

  String _shortPosture(String raw) {
    if (raw.isEmpty) return "รอสัญญาณ";
    if (raw.contains("หงาย")) return "นอนหงาย";
    if (raw.contains("คว่ำ")) return "นอนคว่ำ";
    if (raw.contains("ซ้าย")) return "ตะแคงซ้าย";
    if (raw.contains("ขวา")) return "ตะแคงขวา";
    if (raw.contains("ยืน")) return "ยืน / นั่ง";
    if (raw.contains("เคลื่อนไหว")) return "เคลื่อนไหว";
    return raw;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<AppModel, SleepSessionModel>(
      builder: (context, appModel, session, _) {
        final Device? primary = appModel.connectedDevices.isNotEmpty
            ? appModel.connectedDevices.first
            : null;
        final DeviceModel? dev =
            primary != null ? appModel.getOrCreateDeviceModel(primary) : null;

        if (dev != null) {
          session.attachDeviceIfRecording(dev);
          return AnimatedBuilder(
            animation: dev,
            builder: (context, _) => _buildNightBody(context, appModel, session, dev),
          );
        }
        return _buildNightBody(context, appModel, session, null);
      },
    );
  }

  Widget _buildNightBody(
    BuildContext context,
    AppModel appModel,
    SleepSessionModel session,
    DeviceModel? dev,
  ) {
    final bool hasRealHr = dev != null && dev.hrBpm > 0;
    final String hrText = hasRealHr ? dev.hrBpm.round().toString() : "--";

    final bool hasRealRr = dev != null && dev.rrMs > 0;
    final String rrText = hasRealRr ? dev.rrMs.toString() : "--";
    final double? liveHrv = session.liveHrvRmssd;

    final String timerDisplay = session.isRecording
        ? session.formatDuration(session.elapsed)
        : "00:00:00";

    final String postureLabel = dev != null && dev.posture.isNotEmpty
        ? _shortPosture(dev.posture)
        : "รอ IMU";

    final bool accActive = dev != null && dev.accelerometerSubscribed;
    final String syncText = appModel.isWebConnected ? "ซิงก์ปกติ ✓" : "ออฟไลน์";

    // Prepare chart data strictly from real Movesense chest-strap sensors
    late String chartTitle;
    late List<double> chartValues;
    late double cMin;
    late double cMax;
    double? cThresh;
    late Color cColor;
    late List<double> cTicks;
    late List<String> cXLabels;
    late String cEmpty;

    if (_chartMode == 0) {
      chartTitle = "คลื่น ECG สด (Movesense PSG)";
      final samples = dev?.ecgSamples ?? const <double>[];
      chartValues = samples.length > 140
          ? samples.sublist(samples.length - 140)
          : List<double>.from(samples);
      double minV = -200;
      double maxV = 200;
      if (chartValues.length >= 2) {
        minV = chartValues.reduce((a, b) => a < b ? a : b);
        maxV = chartValues.reduce((a, b) => a > b ? a : b);
        if ((maxV - minV) < 40) {
          minV -= 20;
          maxV += 20;
        }
      }
      cMin = minV;
      cMax = maxV;
      cThresh = null;
      cColor = SomnoColors.coral;
      cTicks = [maxV, (maxV + minV) / 2, minV];
      cXLabels = ["-2 วิ", "-1 วิ", "สด"];
      cEmpty = "กดเปิด ECG เพื่อแสดงคลื่นไฟฟ้าหัวใจสดจาก Movesense";
    } else if (_chartMode == 1) {
      chartTitle = "แนวโน้มอัตราการเต้นหัวใจ (HR)";
      chartValues = session.hrHistory;
      cMin = 45;
      cMax = 120;
      cThresh = null;
      cColor = SomnoColors.coral;
      cTicks = [120, 95, 70, 45];
      cXLabels = ["เริ่มต้น", "กลางช่วง", "ล่าสุด"];
      cEmpty = "เริ่มบันทึกพร้อมเปิด HR เพื่อดูแนวโน้มจริง";
    } else if (_chartMode == 2) {
      chartTitle = "การเคลื่อนไหวทรวงอก (Chest ACC)";
      chartValues = session.accMagHistory;
      cMin = 7;
      cMax = 13;
      cThresh = null;
      cColor = SomnoColors.tealBright;
      cTicks = [13, 11, 9, 7];
      cXLabels = ["เริ่มต้น", "กลางช่วง", "ล่าสุด"];
      cEmpty = "เริ่มบันทึกพร้อมเปิด ACC เพื่อดูแรงเคลื่อนไหวทรวงอก";
    } else {
      chartTitle = "แนวโน้ม SpO₂ (Wellue O2Ring)";
      chartValues = const <double>[];
      cMin = 70;
      cMax = 100;
      cThresh = 90;
      cColor = SomnoColors.skyBright;
      cTicks = [100, 90, 80, 70];
      cXLabels = ["-10 น.", "-6 น.", "-3 น.", "ล่าสุด"];
      cEmpty = "รอเชื่อมต่อ Wellue O2Ring (ยังไม่มีข้อมูล SpO₂)";
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            SomnoColors.nightTop,
            SomnoColors.nightMid,
            SomnoColors.nightBottom,
          ],
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Night Header
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "NIGHT RECORDING MODE",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.9,
                            color: SomnoColors.indigoSoft,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          "กำลังบันทึกการนอน",
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: SomnoColors.nightText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: session.isRecording
                          ? const Color(0x2410B981)
                          : const Color(0x1F94A3B8),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: session.isRecording
                            ? const Color(0x5210B981)
                            : const Color(0x3894A3B8),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: session.isRecording
                                ? SomnoColors.emeraldBright
                                : SomnoColors.nightMuted,
                            shape: BoxShape.circle,
                            boxShadow: session.isRecording
                                ? const [
                                    BoxShadow(
                                      color: SomnoColors.emeraldBright,
                                      blurRadius: 6,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          session.isRecording ? "บันทึกอยู่" : "พร้อมบันทึก",
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: session.isRecording
                                ? SomnoColors.emeraldBright
                                : SomnoColors.nightMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Real-Time Lead-Off / Missing HR Alert Banner (ViHealth / WatchPAT)
              if (session.isRecording && session.isLeadOffWarning) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0x38EF4444),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0x99F87171)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: Color(0xFFFCA5A5),
                        size: 22,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          "เตือน: ไม่พบสัญญาณ HR/ขั้ว ECG (${session.consecutiveMissingHrSec} วิ) — กรุณาตรวจสอบสายรัดอก Movesense ให้แนบผิวสนิท",
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFFEE2E2),
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // Hero Timer Card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 15),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xB81E2952), Color(0xEB0F172A)],
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0x576366F1)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x59000000),
                      blurRadius: 24,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    const Text(
                      "ระยะเวลาบันทึกต่อเนื่อง (Batch Logging)",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: SomnoColors.nightMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      timerDisplay,
                      style: const TextStyle(
                        fontSize: 42,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.5,
                        color: Colors.white,
                        fontFamily: 'monospace',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        _DarkChip(
                          label: session.isRecording
                              ? "● CSV ${session.csvRowsWritten} แถว (${session.liveSignalQualityPct}%)"
                              : "● ออฟไลน์ CSV 1 Hz",
                        ),
                        _DarkChip(
                          label: session.isForegroundServiceActive
                              ? "☾ ล็อกจอได้ ✓"
                              : "☾ ปิดหน้าจอได้",
                        ),
                        _DarkChip(
                          label: appModel.isAutoReconnecting
                              ? "⟳ เชื่อม BLE ใหม่..."
                              : (session.batterySaverEcgMode &&
                                      session.ecgSnapshotCaptured
                                  ? "⚡ ประหยัดแบตถ่าน"
                                  : "ซิงก์ 1 Hz"),
                        ),
                      ],
                    ),
                    if (session.isRecording &&
                        session.activeCsvFileName != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        "ไฟล์: ${session.activeCsvFileName}",
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          fontFamily: 'monospace',
                          color: SomnoColors.nightSubtle,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // 2 Live Telemetry Cards
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(13),
                      decoration: SomnoColors.darkCardDecoration(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "อัตราการเต้นหัวใจ",
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: SomnoColors.nightMuted,
                                ),
                              ),
                              Icon(
                                Icons.favorite_rounded,
                                size: 15,
                                color: SomnoColors.coral,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                hrText,
                                style: const TextStyle(
                                  fontSize: 31,
                                  fontWeight: FontWeight.w800,
                                  color: SomnoColors.coral,
                                  fontFamily: 'monospace',
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Text(
                                "bpm",
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: SomnoColors.nightMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            width: double.infinity,
                            height: 26,
                            child: CustomPaint(
                              painter: EcgSparklinePainter(
                                samples: dev?.ecgSamples ?? const [],
                                showDemoWave: false,
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            hasRealRr
                                ? "R-R: $rrText ms${liveHrv != null ? ' • RMSSD ${liveHrv.toStringAsFixed(0)}ms' : ''}"
                                : "Movesense PSG • ${dev?.ecgSampleRate ?? 125} Hz",
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: SomnoColors.nightSubtle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(13),
                      decoration: SomnoColors.darkCardDecoration(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  "ออกซิเจน SpO₂",
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: SomnoColors.nightMuted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                "--",
                                style: TextStyle(
                                  fontSize: 31,
                                  fontWeight: FontWeight.w800,
                                  color: SomnoColors.skyBright,
                                  fontFamily: 'monospace',
                                ),
                              ),
                              SizedBox(width: 4),
                              Text(
                                "%",
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: SomnoColors.nightMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 11),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final double w = constraints.maxWidth;
                              return Stack(
                                children: [
                                  Container(
                                    height: 7,
                                    width: w,
                                    decoration: BoxDecoration(
                                      color: const Color(0x2994A3B8),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                  Positioned(
                                    left: w * 0.667,
                                    top: 0,
                                    bottom: 0,
                                    child: Container(
                                      width: 1.5,
                                      color: Colors.white.withValues(alpha: 0.7),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 4),
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "70%",
                                style: TextStyle(
                                  fontSize: 9,
                                  color: SomnoColors.nightSubtle,
                                  fontFamily: 'monospace',
                                ),
                              ),
                              Text(
                                "90%",
                                style: TextStyle(
                                  fontSize: 9,
                                  color: SomnoColors.coral,
                                  fontFamily: 'monospace',
                                ),
                              ),
                              Text(
                                "100%",
                                style: TextStyle(
                                  fontSize: 9,
                                  color: SomnoColors.nightSubtle,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          const Text(
                            "รออุปกรณ์ O2Ring",
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: SomnoColors.nightSubtle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Dark Trend Chart Card (Real Movesense ECG / HR / ACC + Blank SpO2)
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                decoration: SomnoColors.darkCardDecoration(),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            chartTitle,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        _ChartModePill(
                          label: "ECG",
                          active: _chartMode == 0,
                          onTap: () => setState(() => _chartMode = 0),
                        ),
                        const SizedBox(width: 4),
                        _ChartModePill(
                          label: "HR",
                          active: _chartMode == 1,
                          onTap: () => setState(() => _chartMode = 1),
                        ),
                        const SizedBox(width: 4),
                        _ChartModePill(
                          label: "ACC",
                          active: _chartMode == 2,
                          onTap: () => setState(() => _chartMode = 2),
                        ),
                        const SizedBox(width: 4),
                        _ChartModePill(
                          label: "SpO₂",
                          active: _chartMode == 3,
                          onTap: () => setState(() => _chartMode = 3),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      height: 158,
                      child: CustomPaint(
                        painter: NightTrendChartPainter(
                          values: chartValues,
                          minVal: cMin,
                          maxVal: cMax,
                          thresholdValue: cThresh,
                          lineColor: cColor,
                          yTicks: cTicks,
                          xLabels: cXLabels,
                          emptyMessage: cEmpty,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 11),

              // Optional Sensor Control Bar: 1-Click Sleep Preset OR Individual Toggles
              if (dev != null) ...[
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: SomnoColors.darkCardDecoration(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              "ควบคุมเซนเซอร์สายรัดอก (เปิดทั้งหมด / เลือกเอง)",
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFE2E8F0),
                              ),
                            ),
                          ),
                          _ChartModePill(
                            label: "เปิดทั้งหมด",
                            active: dev.hrSubscribed &&
                                dev.ecgSubscribed &&
                                dev.accelerometerSubscribed,
                            onTap: () =>
                                dev.handleRemoteCommand("subscribe_sleep_preset"),
                          ),
                          const SizedBox(width: 5),
                          _ChartModePill(
                            label: "ปิดหมด",
                            active: false,
                            onTap: () =>
                                dev.handleRemoteCommand("unsubscribe_all_sensors"),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _ChartModePill(
                              label: dev.hrSubscribed ? "HR ●" : "HR",
                              active: dev.hrSubscribed,
                              onTap: () => dev.handleRemoteCommand("toggle_hr"),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _ChartModePill(
                              label: dev.ecgSubscribed ? "ECG ●" : "ECG",
                              active: dev.ecgSubscribed,
                              onTap: () => dev.handleRemoteCommand("toggle_ecg"),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: _ChartModePill(
                              label: dev.accelerometerSubscribed ? "ACC ●" : "ACC",
                              active: dev.accelerometerSubscribed,
                              onTap: () => dev.handleRemoteCommand("toggle_acc"),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 11),
              ],

              // 3 Mini Dark Status Strip
              Row(
                children: [
                  Expanded(
                    child: _MiniDarkPill(
                      label: "การบันทึกข้อมูล",
                      value: session.isRecording
                          ? (appModel.isWebConnected
                              ? "CSV + Web ✓"
                              : "CSV ในเครื่อง ✓")
                          : syncText,
                      valueColor: (session.isRecording ||
                              appModel.isWebConnected)
                          ? SomnoColors.emeraldBright
                          : SomnoColors.nightMuted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MiniDarkPill(
                      label: "ท่านอน (IMU)",
                      value: appModel.isAutoReconnecting
                          ? "กำลังเชื่อมใหม่"
                          : postureLabel,
                      valueColor: appModel.isAutoReconnecting
                          ? SomnoColors.amberBright
                          : SomnoColors.indigoLight,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _MiniDarkPill(
                      label: "ทรวงอก (ACC)",
                      value: accActive ? "ตรวจจับปกติ" : "รอสัญญาณ",
                      valueColor: accActive
                          ? SomnoColors.tealBright
                          : SomnoColors.nightMuted,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Stop / Start Recording CTA
              InkWell(
                onTap: () async {
                  if (session.isRecording) {
                    // Guard against accidental tap during long overnight recording (>5 min)
                    if (session.elapsed.inMinutes >= 5) {
                      final bool? confirmed = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          title: const Text(
                            "หยุดบันทึกการนอน?",
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: SomnoColors.textPrimary,
                            ),
                          ),
                          content: Text(
                            "บันทึกไปแล้ว ${session.formatDuration(session.elapsed)} (${session.csvRowsWritten} แถว CSV)\n\nเมื่อกดหยุด ไฟล์ CSV จะถูกบันทึกเสร็จสมบูรณ์และพร้อมแชร์ส่งให้ Dashboard ทันทีครับ",
                            style: const TextStyle(
                              fontSize: 13,
                              color: SomnoColors.textSecondary,
                              height: 1.45,
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text("บันทึกต่อ"),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: SomnoColors.crimson,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text("หยุดและบันทึกไฟล์"),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true) return;
                    }
                    session.stopRecording();
                    widget.onSessionCompleted();
                  } else {
                    session.startRecording(
                      dev,
                      patientId: session.defaultPatientId,
                    );
                  }
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  width: double.infinity,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: session.isRecording
                        ? SomnoColors.stopCtaGradient
                        : SomnoColors.primaryCtaGradient,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: session.isRecording
                            ? const Color(0x59E11D48)
                            : const Color(0x4D4338CA),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        session.isRecording
                            ? Icons.stop_rounded
                            : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        session.isRecording
                            ? "หยุดบันทึกและส่งวิเคราะห์ AI"
                            : "เริ่มบันทึกการนอนข้ามคืน",
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DarkChip extends StatelessWidget {
  final String label;
  const _DarkChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: Color(0xFFCBD5E1),
        ),
      ),
    );
  }
}

class _ChartModePill extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ChartModePill({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: active
              ? const Color(0x3338BDF8)
              : Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active
                ? const Color(0x8838BDF8)
                : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: active ? SomnoColors.skyBright : SomnoColors.nightMuted,
          ),
        ),
      ),
    );
  }
}

class _MiniDarkPill extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _MiniDarkPill({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xD9111A2E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x1F94A3B8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: SomnoColors.nightMuted,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB 2: ผลการนอนคืนนี้ (AI SLEEP REPORT — MATCHES PHONE 3)
// ============================================================================
class _SleepReportTab extends StatelessWidget {
  final VoidCallback onBackHome;

  const _SleepReportTab({required this.onBackHome});

  String _thaiShortDate(DateTime dt) {
    const List<String> months = [
      "",
      "ม.ค.",
      "ก.พ.",
      "มี.ค.",
      "เม.ย.",
      "พ.ค.",
      "มิ.ย.",
      "ก.ค.",
      "ส.ค.",
      "ก.ย.",
      "ต.ค.",
      "พ.ย.",
      "ธ.ค.",
    ];
    return "${dt.day.toString().padLeft(2, '0')} ${months[dt.month]}";
  }

  String _durationLabel(Duration d) {
    final double hrs = d.inSeconds / 3600.0;
    if (hrs >= 1.0) {
      return "${hrs.toStringAsFixed(2)} ชม.";
    }
    final int m = d.inMinutes;
    final int s = d.inSeconds % 60;
    return "${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')} น.";
  }

  void _showPdfExportDialog(
    BuildContext context,
    SleepSessionSummary summary,
    SleepSessionModel session,
  ) {
    final a = summary.analytics;
    final sb = session.stopBangAssessment;
    final diary = session.diaryForCsv(summary.csvFileName);
    final String summaryText =
        "SomnoSense AI — Movesense PSG Clinical Summary\n"
        "ผู้ทดสอบ: ${summary.patientId.isNotEmpty ? summary.patientId : '-'} | อุปกรณ์: Movesense PSG\n"
        "ระยะเวลาบันทึก: ${_durationLabel(summary.duration)} (${summary.totalSamples} วินาที)\n"
        "คุณภาพสัญญาณตลอดคืน: ${a.signalQualityPct}% (${a.signalQualityGrade})\n"
        "คะแนนคุณภาพการนอน: ${a.sleepQualityScore}/100 | Sleep Efficiency: ${a.sleepEfficiencyPct}%\n"
        "ช่วงการนอน: หลับลึก ${a.deepPct}% • หลับตื้น ${a.lightPct}% • REM-like ${a.remPct}% • ตื่น ${a.awakePct}%\n"
        "ชีพจรเฉลี่ย: ${summary.avgHr > 0 ? '${summary.avgHr.toStringAsFixed(1)} bpm (Min ${summary.minHr.round()} / Max ${summary.maxHr.round()})' : '-'}\n"
        "HRV (RMSSD): ${summary.hrvRmssd != null ? '${summary.hrvRmssd!.toStringAsFixed(1)} ms' : '-'}\n"
        "อัตราการหายใจ (ประมาณ): ${a.estRespRateBpm != null ? '${a.estRespRateBpm} ครั้ง/นาที' : '-'}\n"
        "HR Arousals: ${a.hrArousalCount} ครั้ง (${a.hrArousalPerHour} /ชม.) | พลิกตัว: ${a.postureChanges} ครั้ง\n"
        "ท่านอนหลัก: ${summary.dominantPostureLabel} (${summary.postureBreakdownSub})\n"
        "วิเคราะห์ท่านอน: ${a.positionalInsight}\n"
        "${sb != null ? 'STOP-BANG: ${sb.score}/8 (${sb.riskLevel})\n' : ''}"
        "${diary != null ? 'Sleep Diary: สดชื่น ${diary.freshnessRating}/5 • ตื่นกลางดึก ${diary.awakeningsCount} ครั้ง${diary.symptoms.isNotEmpty ? ' • อาการ: ${diary.symptoms.join(", ")}' : ''}\n' : ''}";

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          "สรุปรายงาน PDF เบื้องต้น",
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: SomnoColors.textPrimary,
          ),
        ),
        content: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: SomnoColors.bgLight,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: SomnoColors.borderLight),
          ),
          child: Text(
            summaryText,
            style: const TextStyle(
              fontSize: 12.5,
              color: SomnoColors.textPrimary,
              height: 1.5,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: summaryText));
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("คัดลอกสรุปรายงานลงคลิปบอร์ดแล้ว")),
              );
            },
            child: const Text(
              "คัดลอกข้อความ",
              style: TextStyle(
                color: SomnoColors.indigo,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: SomnoColors.indigo,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () => Navigator.pop(ctx),
            child: const Text("ปิด"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<AppModel, SleepSessionModel>(
      builder: (context, appModel, session, _) {
        final SleepSessionSummary? summary = session.lastSummary;

        if (session.isLoadingHistoryCsv) {
          return const SafeArea(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: SomnoColors.indigo),
                  SizedBox(height: 12),
                  Text(
                    "กำลังวิเคราะห์ไฟล์ CSV และสร้างกราฟ...",
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: SomnoColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        if (summary == null) {
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "MOVESENSE PSG REPORT",
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.9,
                      color: SomnoColors.sky,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    "ผลการวัดและไฟล์ CSV",
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: SomnoColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: SomnoColors.lightCardDecoration(),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.monitor_heart_outlined,
                          size: 40,
                          color: SomnoColors.indigo,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          "ยังไม่มีผลสรุปรอบล่าสุด",
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: SomnoColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          "เชื่อมต่อสายรัดอก Movesense PSG แล้วกดเริ่มบันทึกข้ามคืน แอปจะเซฟไฟล์ CSV ลงเครื่องทุกวินาที แม้ปิดหน้าจอหรือไม่ได้ต่อคอมไว้",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: SomnoColors.textMuted,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton(
                          onPressed: onBackHome,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: SomnoColors.indigo,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text("กลับไปเชื่อมต่อสายรัดอก"),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  StopBangAndDiaryCard(session: session),
                  const SizedBox(height: 14),
                  _SavedCsvHistorySection(session: session),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    InkWell(
                      onTap: onBackHome,
                      borderRadius: BorderRadius.circular(11),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: const Icon(
                          Icons.chevron_left_rounded,
                          color: SomnoColors.textPrimary,
                          size: 22,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "MOVESENSE PSG REPORT",
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.9,
                              color: SomnoColors.sky,
                            ),
                          ),
                          SizedBox(height: 1),
                          Text(
                            "สรุปผลจริงจากสายรัดอก",
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                              color: SomnoColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: "ลบผลสรุปนี้",
                      onPressed: () => session.clearLastSummary(),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: SomnoColors.crimson,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Text(
                        _thaiShortDate(summary.endTime),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: SomnoColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // Hero Semi-Circular AHI Gauge Card (Blank -- for O2Ring + Real Movesense Stats)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: SomnoColors.borderLight),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0B0F172A),
                        blurRadius: 18,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      SizedBox(
                        width: 260,
                        height: 128,
                        child: Stack(
                          alignment: Alignment.bottomCenter,
                          children: [
                            const Positioned.fill(
                              child: CustomPaint(
                                painter: AhiSemiGaugePainter(ahi: null),
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.only(bottom: 4),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    "AHI (รอข้อมูล O2Ring)",
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: SomnoColors.textMuted,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    "--",
                                    style: TextStyle(
                                      fontSize: 36,
                                      fontWeight: FontWeight.w800,
                                      height: 1.0,
                                      color: SomnoColors.textMuted,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    "ครั้ง / ชั่วโมง",
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: SomnoColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: const Color(0xFFA7F3D0)),
                        ),
                        child: Text(
                          "บันทึก Movesense สำเร็จ • ${_durationLabel(summary.duration)} (${summary.totalSamples} ตัวอย่าง)",
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: SomnoColors.emeraldDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 11),

                // 2x2 Cards: Blank O2Ring Slots + Real Movesense Chest Strap Metrics
                Row(
                  children: [
                    const Expanded(
                      child: _SummaryMetricCard(
                        title: "ODI 3% / 4%",
                        dotColor: SomnoColors.sky,
                        value: "--",
                        sub: "รอข้อมูล O2Ring",
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: _SummaryMetricCard(
                        title: "SpO₂ ต่ำสุด",
                        dotColor: SomnoColors.crimson,
                        value: "--",
                        sub: "รอข้อมูล O2Ring",
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _SummaryMetricCard(
                        title: "ชีพจรเฉลี่ย & HRV",
                        dotColor: SomnoColors.amber,
                        value: summary.avgHr > 0
                            ? "${summary.avgHr.round()} bpm"
                            : "--",
                        sub: summary.hrvRmssd != null
                            ? "RMSSD ${summary.hrvRmssd!.toStringAsFixed(0)}ms • ${summary.minHr.round()}-${summary.maxHr.round()}"
                            : (summary.maxHr > 0
                                ? "ต่ำสุด ${summary.minHr.round()} • สูงสุด ${summary.maxHr.round()}"
                                : "Movesense PSG"),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SummaryMetricCard(
                        title: "ท่านอนหลัก (IMU)",
                        dotColor: SomnoColors.indigo,
                        value: summary.dominantPostureLabel,
                        isMono: false,
                        valueFontSize: 17,
                        sub: summary.postureBreakdownSub,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Deep Sleep Analytics: Signal Quality %, Resp Rate, Sleep Efficiency,
                // Hypnogram / HR / ACC / ECG Charts, and Positional Comparison
                ReportAnalyticsPanel(summary: summary),

                const SizedBox(height: 12),

                // STOP-BANG & Morning Sleep Diary linked to this night
                StopBangAndDiaryCard(
                  session: session,
                  linkedCsvFileName: summary.csvFileName,
                ),

                const SizedBox(height: 14),

                // Saved CSV Export Card for This Session (1-Tap Share to LINE / Drive / Downloads)
                if (summary.csvFilePath != null &&
                    summary.csvFilePath!.isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.table_chart_rounded,
                              size: 18,
                              color: SomnoColors.emeraldDark,
                            ),
                            const SizedBox(width: 7),
                            const Expanded(
                              child: Text(
                                "บันทึกไฟล์ CSV ลงเครื่องสำเร็จ",
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: SomnoColors.emeraldDark,
                                ),
                              ),
                            ),
                            Text(
                              "${summary.csvRowsWritten} แถว",
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: SomnoColors.emeraldDark,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          summary.csvFileName ?? summary.csvFilePath!,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF047857),
                            fontFamily: 'monospace',
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              flex: 12,
                              child: ElevatedButton.icon(
                                onPressed: () async {
                                  final ok = await session.shareCsvFile(
                                    summary.csvFilePath!,
                                    subject: summary.csvFileName,
                                  );
                                  if (!ok && context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                            "ไม่สามารถเปิดหน้าแชร์ไฟล์ได้"),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.share_rounded, size: 16),
                                label: const Text(
                                  "แชร์ CSV (LINE / Drive)",
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: SomnoColors.emerald,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 11),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 9,
                              child: OutlinedButton.icon(
                                onPressed: () async {
                                  final savedLoc =
                                      await session.saveCsvToDownloads(
                                    summary.csvFilePath!,
                                    fileName: summary.csvFileName,
                                  );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          savedLoc != null
                                              ? "เซฟไฟล์ไว้ที่ $savedLoc แล้ว"
                                              : (OvernightPlatform.isIosNative
                                                  ? "เซฟไฟล์ลงแอป Files ไม่สำเร็จ"
                                                  : "เซฟลง Downloads ไม่สำเร็จ"),
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.save_alt_rounded,
                                    size: 16),
                                label: Text(
                                  OvernightPlatform.isIosNative
                                      ? "Files"
                                      : "Downloads",
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: SomnoColors.emeraldDark,
                                  side: const BorderSide(
                                      color: Color(0xFF6EE7B7)),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 11),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Dual Action Buttons
                Row(
                  children: [
                    Expanded(
                      flex: 115,
                      child: InkWell(
                        onTap: () =>
                            _showPdfExportDialog(context, summary, session),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                SomnoColors.indigoDeep,
                                SomnoColors.indigo,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x454338CA),
                                blurRadius: 16,
                                offset: Offset(0, 6),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.download_rounded,
                                size: 17,
                                color: Colors.white,
                              ),
                              SizedBox(width: 6),
                              Text(
                                "คัดลอกรายงาน",
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 100,
                      child: InkWell(
                        onTap: () {
                          appModel.triggerWebAutoDiscovery();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                appModel.isWebConnected
                                    ? "ซิงก์ข้อมูลขึ้น Web Dashboard แล้ว (${appModel.webServerUrl})"
                                    : "กำลังค้นหา Web Dashboard อัตโนมัติ...",
                              ),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                appModel.isWebConnected
                                    ? Icons.check_rounded
                                    : Icons.cloud_upload_outlined,
                                size: 17,
                                color: appModel.isWebConnected
                                    ? SomnoColors.emerald
                                    : SomnoColors.indigo,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                appModel.isWebConnected
                                    ? "ซิงก์เว็บแล้ว"
                                    : "ซิงก์ขึ้นเว็บ",
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: SomnoColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),
                _SavedCsvHistorySection(session: session),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SubStatText extends StatelessWidget {
  final String label;
  final String val;

  const _SubStatText({required this.label, required this.val});

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: SomnoColors.textSecondary,
        ),
        children: [
          TextSpan(text: label),
          TextSpan(
            text: val,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: SomnoColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryMetricCard extends StatelessWidget {
  final String title;
  final Color dotColor;
  final String value;
  final String sub;
  final Color? valueColor;
  final bool isMono;
  final double valueFontSize;

  const _SummaryMetricCard({
    required this.title,
    required this.dotColor,
    required this.value,
    required this.sub,
    this.valueColor,
    this.isMono = true,
    this.valueFontSize = 22,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: SomnoColors.lightCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: SomnoColors.textMuted,
                  ),
                ),
              ),
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: valueFontSize,
              fontWeight: FontWeight.w800,
              color: valueColor ?? SomnoColors.textPrimary,
              fontFamily: isMono ? 'monospace' : null,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            sub,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: SomnoColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// TAB 3: ตั้งค่า (WEB SYNC + MOVESENSE RATES + DEMO MODE + RAW SENSORS)
// ============================================================================
class _SettingsTab extends StatelessWidget {
  final VoidCallback onOpenReport;
  const _SettingsTab({required this.onOpenReport});

  void _showWebSyncDialog(BuildContext context, AppModel model) {
    final controller = TextEditingController(text: model.webServerUrl);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          "ตั้งค่าเชื่อมต่อ Web Dashboard",
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: SomnoColors.textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              model.isWebConnected
                  ? "สถานะ: เชื่อมต่อแล้ว (Real-time)"
                  : "สถานะ: ${model.webSyncStatus}",
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: SomnoColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              decoration: InputDecoration(
                hintText: "http://10.200.31.42:8080",
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.wifi_find_rounded, size: 16),
                label: const Text("ค้นหา IP อัตโนมัติ (Auto-Discover)"),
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
            child: const Text("ยกเลิก"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: SomnoColors.indigo,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              model.setWebServerUrl(controller.text);
              Navigator.pop(ctx);
            },
            child: const Text("บันทึก URL"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<AppModel, SleepSessionModel>(
      builder: (context, appModel, session, _) {
        final List<Device> connected = appModel.connectedDevices;
        final DeviceModel? dev = connected.isNotEmpty
            ? appModel.getOrCreateDeviceModel(connected.first)
            : null;

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "SOMNOSENSE AI • SETTINGS",
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                    color: SomnoColors.indigo,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  "ตั้งค่าระบบและอุปกรณ์",
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: SomnoColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),

                // Overnight 8-Hour Background Settings Card
                _OvernightReadinessCard(
                  session: session,
                  batteryPercent: dev?.batteryPercent ?? -1,
                ),

                const SizedBox(height: 12),

                // Web Dashboard Sync Card
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: SomnoColors.lightCardDecoration(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.computer_rounded,
                            size: 18,
                            color: SomnoColors.indigo,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              "เชื่อมต่อ Web Dashboard (Real-time Sync)",
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: SomnoColors.textPrimary,
                              ),
                            ),
                          ),
                          _StatusBadgePill(
                            label: appModel.isWebConnected ? "ออนไลน์" : "ออฟไลน์",
                            connected: appModel.isWebConnected,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "Server: ${appModel.webServerUrl}",
                        style: const TextStyle(
                          fontSize: 12,
                          color: SomnoColors.textSecondary,
                          fontFamily: 'monospace',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  _showWebSyncDialog(context, appModel),
                              icon: const Icon(Icons.edit_rounded, size: 15),
                              label: const Text("ตั้งค่า URL"),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: SomnoColors.indigo,
                                side: const BorderSide(
                                  color: Color(0xFFC7D2FE),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(11),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: appModel.triggerWebAutoDiscovery,
                              icon: const Icon(Icons.wifi_find_rounded, size: 15),
                              label: const Text("Auto-Discover"),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: SomnoColors.indigo,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(11),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Movesense Sensor Rate & Raw Diagnostics Card
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: SomnoColors.lightCardDecoration(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.tune_rounded,
                            size: 18,
                            color: SomnoColors.indigo,
                          ),
                          SizedBox(width: 8),
                          Text(
                            "เครื่องมือทดสอบ Movesense PSG (เซนเซอร์ดิบ)",
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: SomnoColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        connected.isNotEmpty
                            ? "เชื่อมต่อแล้ว: ${connected.first.name ?? 'Movesense'} (SN: ${connected.first.serial ?? '-'})"
                            : "เชื่อมต่อ Movesense PSG ในหน้าหลักก่อนเพื่อเข้าดูเซนเซอร์ดิบ 12 ฟีเจอร์",
                        style: const TextStyle(
                          fontSize: 12,
                          color: SomnoColors.textMuted,
                        ),
                      ),
                      if (dev != null) ...[
                        const SizedBox(height: 12),
                        AnimatedBuilder(
                          animation: dev,
                          builder: (context, _) => Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "ความถี่ ECG (Sample Rate):",
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: SomnoColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                children: [125, 128, 200, 250, 512].map((r) {
                                  final bool sel = dev.ecgSampleRate == r;
                                  return ChoiceChip(
                                    label: Text("$r Hz"),
                                    selected: sel,
                                    selectedColor: const Color(0xFFEEF2FF),
                                    labelStyle: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: sel
                                          ? SomnoColors.indigo
                                          : SomnoColors.textSecondary,
                                    ),
                                    onSelected: (_) => dev.setEcgSampleRate(r),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: connected.isEmpty
                                  ? null
                                  : () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              DeviceInteractionWidget(
                                            connected.first,
                                          ),
                                        ),
                                      );
                                    },
                              icon: const Icon(Icons.sensors_rounded, size: 16),
                              label: const Text(
                                "Sensors (12 ฟีเจอร์)",
                                style: TextStyle(fontSize: 12),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: SomnoColors.textPrimary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(11),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: connected.isEmpty
                                  ? null
                                  : () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => MultiDeviceWidget(
                                            devices: connected,
                                          ),
                                        ),
                                      );
                                    },
                              icon: const Icon(
                                Icons.compare_arrows_rounded,
                                size: 16,
                              ),
                              label: Text(
                                "Multi (${connected.length}/2)",
                                style: const TextStyle(fontSize: 12),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: SomnoColors.textPrimary,
                                side: const BorderSide(
                                  color: Color(0xFFCBD5E1),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(11),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),
                _SavedCsvHistorySection(
                  session: session,
                  onOpenedCsv: onOpenReport,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}


// ============================================================================
// OVERNIGHT 8-HOUR READINESS CARD (BATTERY OPT + ECG SAVER + TESTER ID)
// ============================================================================
class _OvernightReadinessCard extends StatelessWidget {
  final SleepSessionModel session;
  final int batteryPercent;

  const _OvernightReadinessCard({
    required this.session,
    required this.batteryPercent,
  });

  void _editTesterIdDialog(BuildContext context) {
    final controller = TextEditingController(text: session.defaultPatientId);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          "ตั้งชื่อ / รหัสผู้ทดสอบ",
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: SomnoColors.textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "ชื่อนี้จะถูกใช้ตั้งชื่อไฟล์ CSV (เช่น somnosense_Friend8h_20261219.csv) เพื่อแยกคนทดสอบได้ง่าย",
              style: TextStyle(
                fontSize: 12,
                color: SomnoColors.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              autofocus: true,
              decoration: InputDecoration(
                hintText: "เช่น Friend-8h หรือ PN-001",
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("ยกเลิก"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: SomnoColors.indigo,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: () {
              session.setDefaultPatientId(controller.text);
              Navigator.pop(ctx);
            },
            child: const Text("บันทึก"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool bgReady = session.isIgnoringBatteryOptimizations;
    final String testerLabel = session.defaultPatientId.isNotEmpty
        ? session.defaultPatientId
        : "Sleep-8h (ค่าเริ่มต้น)";

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: SomnoColors.lightCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.bedtime_rounded,
                size: 17,
                color: SomnoColors.indigo,
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  "โหมดบันทึกการนอน 8 ชม. (Offline CSV)",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: SomnoColors.textPrimary,
                  ),
                ),
              ),
              _StatusBadgePill(
                label: bgReady ? "พร้อม 8 ชม." : "ตั้งค่าแบต",
                connected: bgReady,
                pending: !bgReady,
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Tester Name / Patient ID Row
          InkWell(
            onTap: () => _editTesterIdDialog(context),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: SomnoColors.bgLight,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: SomnoColors.borderLight),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.person_outline_rounded,
                    size: 16,
                    color: SomnoColors.textSecondary,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      "ผู้ทดสอบ: $testerLabel",
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: SomnoColors.textPrimary,
                      ),
                    ),
                  ),
                  const Text(
                    "แก้ไข",
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: SomnoColors.indigo,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 9),

          // 8-Hour Movesense Coin-Cell Battery Saver ECG Switch
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: SomnoColors.bgLight,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: SomnoColors.borderLight),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "ประหยัดแบตถ่าน Movesense (แนะนำ 8 ชม.)",
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: SomnoColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        "อัด ECG ตัวอย่าง ~20 วิ แล้วปิดสตรีม ECG เหลือ HR + R-R + ACC + ท่านอน ตลอดคืน",
                        style: TextStyle(
                          fontSize: 10.5,
                          color: SomnoColors.textMuted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: session.batterySaverEcgMode,
                  activeThumbColor: SomnoColors.indigo,
                  onChanged: session.setBatterySaverEcgMode,
                ),
              ],
            ),
          ),

          const SizedBox(height: 9),

          // Battery Optimization (Android) / Low Power Mode (iOS) Readiness Row
          if (!bgReady)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await session.requestIgnoreBatteryOptimizations();
                },
                icon: const Icon(Icons.battery_saver_rounded, size: 16),
                label: Text(
                  OvernightPlatform.isIosNative
                      ? "ปิดโหมดประหยัดพลังงาน iOS (Settings > Battery กันตัด Bluetooth)"
                      : "ปิดโหมดประหยัดแบตแอป (กัน Android ตัด Bluetooth ตอนล็อกจอ)",
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFB45309),
                  backgroundColor: const Color(0xFFFFFBEB),
                  side: const BorderSide(color: Color(0xFFFDE68A)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            )
          else
            Row(
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  size: 15,
                  color: SomnoColors.emerald,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    OvernightPlatform.isIosNative
                        ? "พร้อมบันทึก BLE เบื้องหลังบน iOS + ล็อกหน้าจอนอน 8 ชม. แล้ว"
                        : "อนุญาตให้รันเบื้องหลัง + ล็อกหน้าจอนอน 8 ชม. เรียบร้อยแล้ว",
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: SomnoColors.emeraldDark,
                    ),
                  ),
                ),
              ],
            ),

          if (batteryPercent >= 0 && batteryPercent < 50) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Text(
                "⚠ แบตสายรัดอก Movesense เหลือ $batteryPercent% แนะนำเปลี่ยนถ่าน CR2025 ใหม่ก่อนใส่นอน 8 ชม.",
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFB91C1C),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ============================================================================
// SAVED CSV RECORDINGS LIST ON PHONE (SHARE / DOWNLOADS / DELETE)
// ============================================================================
class _SavedCsvHistorySection extends StatelessWidget {
  final SleepSessionModel session;
  final VoidCallback? onOpenedCsv;

  const _SavedCsvHistorySection({
    required this.session,
    this.onOpenedCsv,
  });

  String _formatDateTime(DateTime dt) {
    final String d = dt.day.toString().padLeft(2, '0');
    final String m = dt.month.toString().padLeft(2, '0');
    final String h = dt.hour.toString().padLeft(2, '0');
    final String min = dt.minute.toString().padLeft(2, '0');
    return "$d/$m/${dt.year} $h:$min";
  }

  @override
  Widget build(BuildContext context) {
    final List<SavedCsvRecording> files = session.savedRecordings;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: SomnoColors.lightCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.folder_copy_outlined,
                size: 17,
                color: SomnoColors.indigo,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  "ไฟล์ CSV ที่บันทึกในเครื่อง (${files.length})",
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: SomnoColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: "รีเฟรชรายการไฟล์",
                onPressed: session.refreshSavedRecordings,
                icon: const Icon(
                  Icons.refresh_rounded,
                  size: 18,
                  color: SomnoColors.indigo,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            "ไฟล์ทั้งหมดถูกบันทึกไว้ในเครื่องมือถืออย่างถาวร สามารถกดแชร์ส่งทาง LINE / Google Drive แล้วนำไปกด Import CSV บน Web Dashboard ได้เลย",
            style: TextStyle(
              fontSize: 11.5,
              color: SomnoColors.textMuted,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          if (files.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
              decoration: BoxDecoration(
                color: SomnoColors.bgLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: SomnoColors.borderLight),
              ),
              child: const Text(
                "ยังไม่มีไฟล์บันทึกการนอนในเครื่อง — พอกดเริ่มบันทึกการนอน ไฟล์ .csv จะถูกสร้างและแสดงที่นี่อัตโนมัติ",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: SomnoColors.textMuted,
                ),
              ),
            )
          else
            Column(
              children: files.map((rec) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: SomnoColors.bgLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: SomnoColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.description_outlined,
                            size: 16,
                            color: SomnoColors.indigo,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              rec.fileName,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'monospace',
                                color: SomnoColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "${_formatDateTime(rec.modifiedAt)} • ${rec.rowCount} แถว (~${rec.approxDurationLabel}) • ${rec.formattedSize}",
                        style: const TextStyle(
                          fontSize: 11,
                          color: SomnoColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                final ok = await session
                                    .openSavedCsvAsSummary(rec.filePath);
                                if (ok) {
                                  onOpenedCsv?.call();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                            "เปิดวิเคราะห์ไฟล์ ${rec.fileName} แล้ว"),
                                        duration: const Duration(seconds: 2),
                                      ),
                                    );
                                  }
                                } else if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text("ไม่สามารถอ่านไฟล์ CSV นี้ได้"),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.analytics_outlined, size: 14),
                              label: const Text(
                                "ดูกราฟ",
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: SomnoColors.emerald,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 7),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(9),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                final ok = await session.shareCsvFile(
                                  rec.filePath,
                                  subject: rec.fileName,
                                );
                                if (!ok && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text("แชร์ไฟล์ไม่สำเร็จ"),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.share_rounded, size: 14),
                              label: const Text(
                                "แชร์",
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: SomnoColors.indigo,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 7),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(9),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          OutlinedButton(
                            onPressed: () async {
                              final saved = await session.saveCsvToDownloads(
                                rec.filePath,
                                fileName: rec.fileName,
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      saved != null
                                          ? "เซฟไว้ที่ $saved แล้ว"
                                          : (OvernightPlatform.isIosNative
                                              ? "เซฟไฟล์ลงแอป Files ไม่สำเร็จ"
                                              : "เซฟลง Downloads ไม่สำเร็จ"),
                                    ),
                                  ),
                                );
                              }
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: SomnoColors.textPrimary,
                              side: const BorderSide(
                                color: Color(0xFFCBD5E1),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 7,
                              ),
                              minimumSize: Size.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                            child: const Icon(Icons.save_alt_rounded, size: 16),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: "ลบไฟล์",
                            onPressed: () async {
                              final bool? ok = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  backgroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  title: const Text(
                                    "ลบไฟล์บันทึกการนอน?",
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  content: Text(
                                    "ต้องการลบไฟล์ ${rec.fileName} (${rec.rowCount} แถว) ใช่หรือไม่?",
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.pop(ctx, false),
                                      child: const Text("ยกเลิก"),
                                    ),
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: SomnoColors.crimson,
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () =>
                                          Navigator.pop(ctx, true),
                                      child: const Text("ลบไฟล์"),
                                    ),
                                  ],
                                ),
                              );
                              if (ok == true) {
                                await session.deleteSavedRecording(rec.filePath);
                              }
                            },
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: SomnoColors.crimson,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
