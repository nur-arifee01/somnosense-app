package com.tugberka.mdsflutter_example

import android.content.ClipData
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.PowerManager
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {

    companion object {
        private const val CHANNEL = "com.somnosense/overnight"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startForegroundService" -> {
                        val title = call.argument<String>("title") ?: "SomnoSense AI กำลังบันทึกการนอน"
                        val text = call.argument<String>("text") ?: "กำลังบันทึก CSV 1 Hz • ปิดหน้าจอได้"
                        val intent = Intent(this, SleepRecordingService::class.java).apply {
                            action = SleepRecordingService.ACTION_START
                            putExtra(SleepRecordingService.EXTRA_TITLE, title)
                            putExtra(SleepRecordingService.EXTRA_TEXT, text)
                        }
                        try {
                            ContextCompat.startForegroundService(this, intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("FGS_START_FAILED", e.message, null)
                        }
                    }

                    "updateForegroundNotification" -> {
                        val title = call.argument<String>("title") ?: "SomnoSense AI กำลังบันทึกการนอน"
                        val text = call.argument<String>("text") ?: ""
                        val intent = Intent(this, SleepRecordingService::class.java).apply {
                            action = SleepRecordingService.ACTION_UPDATE
                            putExtra(SleepRecordingService.EXTRA_TITLE, title)
                            putExtra(SleepRecordingService.EXTRA_TEXT, text)
                        }
                        try {
                            startService(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }

                    "stopForegroundService" -> {
                        val intent = Intent(this, SleepRecordingService::class.java).apply {
                            action = SleepRecordingService.ACTION_STOP
                        }
                        try {
                            startService(intent)
                        } catch (_: Exception) {
                            stopService(Intent(this, SleepRecordingService::class.java))
                        }
                        result.success(true)
                    }

                    "getRecordingsDir" -> {
                        val base = getExternalFilesDir(null) ?: filesDir
                        val dir = File(base, "sleep_recordings")
                        if (!dir.exists()) {
                            dir.mkdirs()
                        }
                        result.success(dir.absolutePath)
                    }

                    "shareCsvFile" -> {
                        val path = call.argument<String>("path")
                        val subject = call.argument<String>("subject") ?: "SomnoSense AI Sleep CSV"
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_PATH", "CSV path is empty", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val file = File(path)
                            if (!file.exists()) {
                                result.error("NOT_FOUND", "ไม่พบไฟล์ CSV: $path", null)
                                return@setMethodCallHandler
                            }
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                file
                            )
                            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                                // Use */* without EXTRA_TEXT so LINE / Drive / Gmail always attach the CSV file reliably
                                type = "*/*"
                                putExtra(Intent.EXTRA_STREAM, uri)
                                putExtra(Intent.EXTRA_SUBJECT, subject)
                                clipData = ClipData.newRawUri(file.name, uri)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            val chooser = Intent.createChooser(
                                shareIntent,
                                "แชร์ไฟล์ CSV ไปยัง LINE / Drive"
                            ).apply {
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(chooser)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SHARE_FAILED", e.message, null)
                        }
                    }

                    "saveCopyToDownloads" -> {
                        val path = call.argument<String>("path")
                        val fileName = call.argument<String>("fileName")
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_PATH", "CSV path is empty", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val savedDisplay = copyFileToDownloads(File(path), fileName)
                            result.success(savedDisplay)
                        } catch (e: Exception) {
                            result.error("SAVE_DOWNLOADS_FAILED", e.message, null)
                        }
                    }

                    "isIgnoringBatteryOptimizations" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                            result.success(pm.isIgnoringBatteryOptimizations(packageName))
                        } else {
                            result.success(true)
                        }
                    }

                    "requestIgnoreBatteryOptimizations" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            try {
                                val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                                    data = Uri.parse("package:$packageName")
                                }
                                startActivity(intent)
                                result.success(true)
                            } catch (_: Exception) {
                                try {
                                    val fallback = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                                    startActivity(fallback)
                                    result.success(true)
                                } catch (e2: Exception) {
                                    result.error("BATTERY_SETTINGS_FAILED", e2.message, null)
                                }
                            }
                        } else {
                            result.success(true)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun copyFileToDownloads(src: File, desiredName: String?): String {
        if (!src.exists()) throw IllegalStateException("ไม่พบไฟล์ต้นฉบับ")
        val targetName = if (!desiredName.isNullOrBlank()) desiredName else src.name

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, targetName)
                put(MediaStore.MediaColumns.MIME_TYPE, "text/csv")
                put(MediaStore.MediaColumns.RELATIVE_PATH, "${Environment.DIRECTORY_DOWNLOADS}/SomnoSense")
            }
            val resolver = contentResolver
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("ไม่สามารถสร้างไฟล์ในโฟลเดอร์ Downloads ได้")
            resolver.openOutputStream(uri)?.use { out ->
                FileInputStream(src).use { input ->
                    input.copyTo(out)
                }
            } ?: throw IllegalStateException("ไม่สามารถเปิด OutputStream ได้")
            return "Downloads/SomnoSense/$targetName"
        } else {
            @Suppress("DEPRECATION")
            val dlDir = File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
                "SomnoSense"
            )
            if (!dlDir.exists()) dlDir.mkdirs()
            val dst = File(dlDir, targetName)
            FileInputStream(src).use { input ->
                FileOutputStream(dst).use { out ->
                    input.copyTo(out)
                }
            }
            return dst.absolutePath
        }
    }
}
