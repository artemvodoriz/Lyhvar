package com.lyhvar.lyhvar

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.InputStreamReader
import java.nio.charset.StandardCharsets
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        private const val SAF_CHANNEL = "com.lyhvar.lyhvar/saf"
        private const val REQ_OPEN_DOCUMENT_TREE = 41001
    }

    private var pendingPickerResult: MethodChannel.Result? = null
    private val ioExecutor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SAF_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickTreeUri" -> {
                        if (pendingPickerResult != null) {
                            result.error("PICKER_ACTIVE", "Directory picker is already active", null)
                            return@setMethodCallHandler
                        }
                        pendingPickerResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PREFIX_URI_PERMISSION
                            )
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, REQ_OPEN_DOCUMENT_TREE)
                    }

                    "hasPersistedPermission" -> {
                        val treeUriStr = call.argument<String>("treeUri")
                        if (treeUriStr.isNullOrBlank()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val hasPerm = contentResolver.persistedUriPermissions.any {
                            it.uri.toString() == treeUriStr && it.isReadPermission && it.isWritePermission
                        }
                        result.success(hasPerm)
                    }

                    "listSyncFiles" -> {
                        val treeUriStr = call.argument<String>("treeUri")
                        if (treeUriStr.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing treeUri", null)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            try {
                                val files = listEncFiles(Uri.parse(treeUriStr))
                                runOnUiThread { result.success(files) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("SAF_LIST_ERROR", e.message, null) }
                            }
                        }
                    }

                    "uploadSyncFile" -> {
                        val treeUriStr = call.argument<String>("treeUri")
                        val fileName = call.argument<String>("fileName")
                        val content = call.argument<String>("content")
                        if (treeUriStr.isNullOrBlank() || fileName.isNullOrBlank() || content == null) {
                            result.error("INVALID_ARGS", "Missing arguments for uploadSyncFile", null)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            try {
                                writeDocument(Uri.parse(treeUriStr), fileName, content)
                                runOnUiThread { result.success(null) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("SAF_UPLOAD_ERROR", e.message, null) }
                            }
                        }
                    }

                    "downloadSyncFile" -> {
                        val treeUriStr = call.argument<String>("treeUri")
                        val fileIdOrName = call.argument<String>("fileIdOrName")
                        if (treeUriStr.isNullOrBlank() || fileIdOrName.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing arguments for downloadSyncFile", null)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            try {
                                val text = readDocument(Uri.parse(treeUriStr), fileIdOrName)
                                if (text == null) {
                                    runOnUiThread { result.error("FILE_NOT_FOUND", "Sync file not found: $fileIdOrName", null) }
                                } else {
                                    runOnUiThread { result.success(text) }
                                }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("SAF_DOWNLOAD_ERROR", e.message, null) }
                            }
                        }
                    }

                    "deleteSyncFile" -> {
                        val treeUriStr = call.argument<String>("treeUri")
                        val fileIdOrName = call.argument<String>("fileIdOrName")
                        if (treeUriStr.isNullOrBlank() || fileIdOrName.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing arguments for deleteSyncFile", null)
                            return@setMethodCallHandler
                        }
                        ioExecutor.execute {
                            try {
                                deleteDocument(Uri.parse(treeUriStr), fileIdOrName)
                                runOnUiThread { result.success(null) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("SAF_DELETE_ERROR", e.message, null) }
                            }
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_OPEN_DOCUMENT_TREE) {
            val callback = pendingPickerResult
            pendingPickerResult = null
            if (callback == null) return

            if (resultCode == Activity.RESULT_OK && data?.data != null) {
                val uri = data.data!!
                val takeFlags = (data.flags and
                    (Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION))
                    .let {
                        if (it == 0) {
                            Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                        } else {
                            it
                        }
                    }
                try {
                    contentResolver.takePersistableUriPermission(uri, takeFlags)
                } catch (_: SecurityException) {
                    // Some providers may not support persistable flags, still return URI
                }
                callback.success(uri.toString())
            } else {
                callback.success(null)
            }
        }
    }

    private fun listEncFiles(treeUri: Uri): List<Map<String, Any>> {
        val results = mutableListOf<Map<String, Any>>()
        val parentDocId = DocumentsContract.getTreeDocumentId(treeUri)
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentDocId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_LAST_MODIFIED,
            DocumentsContract.Document.COLUMN_SIZE,
            DocumentsContract.Document.COLUMN_MIME_TYPE
        )

        contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            val idIdx = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
            val nameIdx = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
            val modIdx = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_LAST_MODIFIED)
            val sizeIdx = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_SIZE)
            val mimeIdx = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_MIME_TYPE)

            while (cursor.moveToNext()) {
                val mime = cursor.getString(mimeIdx) ?: ""
                if (mime == DocumentsContract.Document.MIME_TYPE_DIR) continue
                val name = cursor.getString(nameIdx) ?: continue
                if (!name.endsWith(".enc")) continue

                val docId = cursor.getString(idIdx)
                val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                val modifiedMs = if (cursor.isNull(modIdx)) 0L else cursor.getLong(modIdx)
                val sizeBytes = if (cursor.isNull(sizeIdx)) 0L else cursor.getLong(sizeIdx)

                results.add(
                    mapOf(
                        "id" to docUri.toString(),
                        "name" to name,
                        "modifiedMs" to modifiedMs,
                        "sizeBytes" to sizeBytes
                    )
                )
            }
        }
        return results
    }

    private fun findChildDocumentUri(treeUri: Uri, displayName: String): Uri? {
        val parentDocId = DocumentsContract.getTreeDocumentId(treeUri)
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, parentDocId)
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME
        )

        contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            val idIdx = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DOCUMENT_ID)
            val nameIdx = cursor.getColumnIndexOrThrow(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
            while (cursor.moveToNext()) {
                val name = cursor.getString(nameIdx)
                if (name == displayName) {
                    val docId = cursor.getString(idIdx)
                    return DocumentsContract.buildDocumentUriUsingTree(treeUri, docId)
                }
            }
        }
        return null
    }

    private fun resolveTargetUri(treeUri: Uri, fileIdOrName: String): Uri? {
        return if (fileIdOrName.startsWith("content://")) {
            Uri.parse(fileIdOrName)
        } else {
            findChildDocumentUri(treeUri, fileIdOrName)
        }
    }

    private fun writeDocument(treeUri: Uri, fileName: String, content: String) {
        val existingUri = findChildDocumentUri(treeUri, fileName)
        val targetUri = existingUri ?: run {
            val parentDocId = DocumentsContract.getTreeDocumentId(treeUri)
            val parentDocUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, parentDocId)
            DocumentsContract.createDocument(
                contentResolver,
                parentDocUri,
                "application/octet-stream",
                fileName
            ) ?: throw IllegalStateException("Failed to create SAF document: $fileName")
        }

        contentResolver.openOutputStream(targetUri, "wt")?.use { out ->
            out.write(content.toByteArray(StandardCharsets.UTF_8))
            out.flush()
        } ?: throw IllegalStateException("Failed to open output stream for: $targetUri")
    }

    private fun readDocument(treeUri: Uri, fileIdOrName: String): String? {
        val targetUri = resolveTargetUri(treeUri, fileIdOrName) ?: return null
        return contentResolver.openInputStream(targetUri)?.use { input ->
            BufferedReader(InputStreamReader(input, StandardCharsets.UTF_8)).readText()
        }
    }

    private fun deleteDocument(treeUri: Uri, fileIdOrName: String) {
        val targetUri = resolveTargetUri(treeUri, fileIdOrName) ?: return
        DocumentsContract.deleteDocument(contentResolver, targetUri)
    }

    override fun onDestroy() {
        ioExecutor.shutdown()
        super.onDestroy()
    }
}
