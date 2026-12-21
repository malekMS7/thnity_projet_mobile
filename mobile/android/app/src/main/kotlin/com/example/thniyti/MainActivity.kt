package com.example.thniyti

import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // En démonstration / évaluation vidéo, les captures d'écran restent actives sauf activation explicite
        if (intent?.getBooleanExtra("enable_flag_secure", false) == true) {
            window.setFlags(
                WindowManager.LayoutParams.FLAG_SECURE,
                WindowManager.LayoutParams.FLAG_SECURE,
            )
        }
        // Protection anti-tapjacking active en permanence
        window.decorView.filterTouchesWhenObscured = true
    }
}
