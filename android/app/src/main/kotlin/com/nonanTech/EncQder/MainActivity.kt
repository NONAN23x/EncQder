package com.nonanTech.EncQder

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.service.quicksettings.TileService
import android.widget.RemoteViews
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private lateinit var channel: MethodChannel
    private val copies = Executors.newSingleThreadExecutor()
    private var ready = false
    private var oldBrightness: Float? = null

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        channel = MethodChannel(engine.dartExecutor.binaryMessenger, "encqder/android")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "ready" -> {
                    ready = true
                    result.success(null)
                    if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0) receive(intent)
                }
                "version" -> {
                    @Suppress("DEPRECATION")
                    val info = packageManager.getPackageInfo(packageName, 0)
                    @Suppress("DEPRECATION")
                    val code = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
                    result.success("Version ${info.versionName} ($code) · Android")
                }
                "appSettings" -> {
                    startActivity(Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                    result.success(null)
                }
                "bright" -> {
                    window.attributes = window.attributes.apply {
                        if (call.arguments == true) {
                            if (oldBrightness == null) oldBrightness = screenBrightness
                            screenBrightness = 1f
                        } else {
                            screenBrightness = oldBrightness ?: -1f
                            oldBrightness = null
                        }
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(value: Intent) {
        super.onNewIntent(value)
        setIntent(value)
        if (ready) receive(value)
    }

    @Suppress("DEPRECATION")
    private fun receive(value: Intent) {
        when (value.action) {
            "encqder.scan", "encqder.create", "encqder.pinned" ->
                channel.invokeMethod(value.action!!.substringAfter('.'), null)
            Intent.ACTION_SEND -> {
                if (value.type == "text/plain") {
                    val text = value.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString() ?: return
                    channel.invokeMethod("text", text)
                } else if (value.type?.startsWith("image/") == true) {
                    val uri = value.getParcelableExtra<Uri>(Intent.EXTRA_STREAM) ?: return
                    if (uri.scheme != "content" || uri.authority?.startsWith(packageName) == true) return
                    copies.execute {
                        val file = File.createTempFile("incoming-", ".img", cacheDir)
                        try {
                            contentResolver.openInputStream(uri)!!.use { input ->
                                file.outputStream().use { output ->
                                    val buffer = ByteArray(32768)
                                    var total = 0
                                    while (true) {
                                        val n = input.read(buffer)
                                        if (n < 0) break
                                        total += n
                                        require(total <= 20 * 1024 * 1024)
                                        output.write(buffer, 0, n)
                                    }
                                }
                            }
                            runOnUiThread {
                                if (isDestroyed) file.delete()
                                else channel.invokeMethod("image", file.path, object : MethodChannel.Result {
                                    override fun success(result: Any?) { file.delete() }
                                    override fun error(code: String, message: String?, details: Any?) { file.delete() }
                                    override fun notImplemented() { file.delete() }
                                })
                            }
                        } catch (_: Exception) {
                            file.delete()
                            runOnUiThread { if (!isDestroyed) channel.invokeMethod("imageError", null) }
                        }
                    }
                }
            }
        }
        setIntent(Intent(this, MainActivity::class.java))
    }

    override fun onDestroy() {
        copies.shutdown()
        super.onDestroy()
    }
}

private fun launch(context: Context, action: String) = Intent(context, MainActivity::class.java)
    .setAction(action).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)

class ScanTile : TileService() {
    override fun onClick() {
        val intent = launch(this, "encqder.scan")
        if (Build.VERSION.SDK_INT >= 34) {
            startActivityAndCollapse(PendingIntent.getActivity(this, 0, intent, PendingIntent.FLAG_IMMUTABLE))
        } else launchLegacy(intent)
    }

    // The PendingIntent overload is unavailable on API 24–33.
    @android.annotation.SuppressLint("StartActivityAndCollapseDeprecated")
    @Suppress("DEPRECATION")
    private fun launchLegacy(intent: Intent) {
        startActivityAndCollapse(intent)
    }
}

class PinnedWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val views = RemoteViews(context.packageName, R.layout.pinned)
        views.setTextViewCompoundDrawables(R.id.pinned, 0, R.drawable.qr, 0, 0)
        views.setOnClickPendingIntent(R.id.pinned, PendingIntent.getActivity(
            context, 1, launch(context, "encqder.pinned"), PendingIntent.FLAG_IMMUTABLE))
        manager.updateAppWidget(ids, views)
    }
}
