package dev.pintdex.app

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.DocumentsContract
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.OutputStream

class MainActivity : FlutterActivity() {
    // The file waiting to be copied once the user picks where to save it.
    private var pendingSave: Pair<String, MethodChannel.Result>? = null

    // The same file, when Android ended the app while the "Save as" screen was
    // open: the Dart side that asked for it is gone, so the copy ends here.
    private var interruptedSave: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        interruptedSave = savedInstanceState?.getString(SAVE_SOURCE_KEY)
        super.onCreate(savedInstanceState)
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        (pendingSave?.first ?: interruptedSave)?.let { outState.putString(SAVE_SOURCE_KEY, it) }
    }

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
        val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
        val pending = pendingSave
        pendingSave = null
        if (pending == null) {
            finishInterruptedSave(uri)
            return
        }
        val (sourcePath, result) = pending
        if (uri == null) {
            result.success(false) // Cancelled.
            return
        }
        // Copy off the main thread so a large backup can't freeze the app.
        Thread {
            try {
                copyTo(uri, sourcePath)
                runOnUiThread { result.success(true) }
            } catch (e: Exception) {
                runOnUiThread { result.error("write_failed", e.message ?: e.toString(), null) }
            }
        }.start()
    }

    private fun finishInterruptedSave(uri: Uri?) {
        val sourcePath = interruptedSave
        interruptedSave = null
        if (uri == null) {
            sourcePath?.let { File(it).delete() }
            return
        }
        Thread {
            val saved = try {
                copyTo(uri, sourcePath)
                true
            } catch (e: Exception) {
                false
            }
            sourcePath?.let { File(it).delete() }
            runOnUiThread {
                val message = if (saved) "File saved" else "The file could not be saved. Please export it again."
                Toast.makeText(applicationContext, message, Toast.LENGTH_LONG).show()
            }
        }.start()
    }

    /** Fills the document at [uri], so a failed save never leaves an empty or half-written file. */
    private fun copyTo(uri: Uri, sourcePath: String?) {
        var writing = false
        try {
            File(sourcePath ?: throw IllegalStateException("Nothing to save")).inputStream().use { input ->
                val output = openEmptied(uri) ?: throw IllegalStateException("Could not open the chosen file")
                writing = true
                output.use { input.copyTo(it) }
            }
        } catch (e: Exception) {
            // The user may have picked an older backup to replace: while
            // nothing was written to it yet, it is still good and must stay.
            if (writing || isEmpty(uri)) {
                try {
                    DocumentsContract.deleteDocument(contentResolver, uri)
                } catch (_: Exception) {
                    // Some storage apps don't allow deleting.
                }
            }
            throw e
        }
    }

    /** Opens [uri] with its old contents cut off. Not every storage app can do that; a new file needs no cutting. */
    private fun openEmptied(uri: Uri): OutputStream? = try {
        contentResolver.openOutputStream(uri, "wt")
    } catch (e: Exception) {
        if (isEmpty(uri)) contentResolver.openOutputStream(uri, "w") else throw e
    }

    private fun isEmpty(uri: Uri): Boolean = try {
        contentResolver.openFileDescriptor(uri, "r")?.use { it.statSize == 0L } ?: false
    } catch (_: Exception) {
        false
    }

    companion object {
        private const val FILES_CHANNEL = "dev.pintdex.app/files"
        private const val SAVE_AS_REQUEST = 4207
        private const val SAVE_SOURCE_KEY = "saveAsSource"
    }
}
