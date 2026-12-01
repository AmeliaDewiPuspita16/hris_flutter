package id.co.biie.portal.hris

import android.os.Bundle
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Android 15+ (targetSdk 35) memaksa tampilan edge-to-edge. Panggilan
        // ini menyamakan perilakunya di Android lama, sesuai rekomendasi
        // Play Console ("Edge-to-edge may not display for all users").
        // Dipanggil setelah super.onCreate supaya menimpa scrim status bar
        // yang dipasang FlutterActivity.
        WindowCompat.enableEdgeToEdge(window)
    }
}
