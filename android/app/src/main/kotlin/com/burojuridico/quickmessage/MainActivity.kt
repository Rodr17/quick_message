package com.burojuridico.quickmessage

import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Expone el paquete y el SHA-1 de la firma del APK para que las
        // llamadas HTTP a Google Maps Web Services (Directions) envíen los
        // encabezados X-Android-Package / X-Android-Cert que exige una API
        // key restringida a apps Android.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "quick_message/app_signature")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getSignature" -> result.success(
                        mapOf("package" to packageName, "sha1" to signingSha1())
                    )
                    else -> result.notImplemented()
                }
            }
    }

    private fun signingSha1(): String? = try {
        val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNING_CERTIFICATES)
                .signingInfo?.apkContentsSigners
        } else {
            @Suppress("DEPRECATION")
            packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNATURES).signatures
        }
        signatures?.firstOrNull()?.let { firma ->
            MessageDigest.getInstance("SHA-1").digest(firma.toByteArray())
                .joinToString("") { "%02X".format(it) }
        }
    } catch (e: Exception) {
        null
    }
}
