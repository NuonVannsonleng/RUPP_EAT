package kh.edu.rupp.rupp_eat

import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.view.View
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Android outlines the whole app in green when a keyboard is used. Flutter shows focus on
        // the buttons and fields themselves, so that outline only looks like a bug.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            findViewById<View>(FLUTTER_VIEW_ID)?.defaultFocusHighlightEnabled = false
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Lets Dart know whether a Google Maps key was configured (android/local.properties).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kh.edu.rupp.rupp_eat/config")
            .setMethodCallHandler { call, result ->
                if (call.method == "hasMapsKey") {
                    val info = packageManager.getApplicationInfo(packageName, PackageManager.GET_META_DATA)
                    val key = info.metaData?.getString("com.google.android.geo.API_KEY") ?: ""
                    result.success(key.startsWith("AIza"))
                } else {
                    result.notImplemented()
                }
            }
    }
}
