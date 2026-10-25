package dev.pintdex.app

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    // The file waiting to be copied once the user picks where to save it.
    private var pendingSave: Pair<String, MethodChannel.Result>? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // file_selector has no "Save as" on Android, so backups use the system
        // document picker (ACTION_CREATE_DOCUMENT) directly.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FILES_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "saveAs" -> {
                    val sourcePath = call.argument<String>("sourcePath")
                    val suggestedName = call.argument<String>("suggestedName")
                    val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
                    if (sourcePath == null || suggestedName == null) {
                        result.error("bad_args", "sourcePath and suggestedName are required", null)
                    } else if (pendingSave != null) {
                        result.error("busy", "Another save is already in progress", null)
                    } else {
                        pendingSave = sourcePath to result
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = mimeType
                            putExtra(Intent.EXTRA_TITLE, suggestedName)
                        }
                        startActivityForResult(intent, SAVE_AS_REQUEST)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != SAVE_AS_REQUEST) return
        val (sourcePath, result) = pendingSave ?: return
        pendingSave = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(false) // Cancelled.
            return
        }
        // Copy off the main thread so a large backup can't freeze the app.
        Thread {
            try {
                val output = contentResolver.openOutputStream(uri, "w")
                    ?: throw IllegalStateException("Could not open the chosen file")
                output.use { out -> File(sourcePath).inputStream().use { it.copyTo(out) } }
                runOnUiThread { result.success(true) }
            } catch (e: Exception) {
                runOnUiThread { result.error("write_failed", e.message ?: e.toString(), null) }
            }
        }.start()
    }

    companion object {
        private const val FILES_CHANNEL = "dev.pintdex.app/files"
        private const val SAVE_AS_REQUEST = 4207
    }
}
