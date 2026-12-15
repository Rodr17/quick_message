package com.burojuridico.quickmessage

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Actualizaciones sin tienda (lib/services/app_updater_service.dart).
 *
 * El instalador se abre con startActivity (sin esperar resultado): Android
 * cierra la app al reemplazarla, así que un callback nunca llegaría.
 */
class MainActivity : FlutterActivity() {
    private val canal = "quick_message/updater"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, canal).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "supportedAbis" -> result.success(Build.SUPPORTED_ABIS.toList())
                    "canInstallPackages" -> result.success(puedeInstalar())
                    "openInstallSettings" -> {
                        abrirAjustesDeInstalacion()
                        result.success(true)
                    }
                    "installApk" -> {
                        val ruta = call.argument<String>("path")
                        if (ruta == null || !File(ruta).exists()) {
                            result.error("no_encontrado", "No existe el archivo de la actualización", null)
                        } else {
                            instalar(File(ruta))
                            result.success(true)
                        }
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("error_nativo", e.message, null)
            }
        }
    }

    private fun puedeInstalar(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) packageManager.canRequestPackageInstalls() else true

    private fun abrirAjustesDeInstalacion() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName"))
        } else {
            Intent(Settings.ACTION_SECURITY_SETTINGS)
        }
        startActivity(intent)
    }

    private fun instalar(apk: File) {
        val uri = FileProvider.getUriForFile(this, "$packageName.updater", apk)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(intent)
    }
}
