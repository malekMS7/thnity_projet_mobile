package com.example.thniyti

import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Empêche les captures d'écran et l'aperçu dans le sélecteur d'applications (données personnelles & point de rencontre)
        window.setFlags(
            WindowManager.LayoutParams.FLAG_SECURE,
            WindowManager.LayoutParams.FLAG_SECURE,
        )
        // Protection anti-tapjacking (superposition d'écran malveillante)
        window.decorView.filterTouchesWhenObscured = true
    }
}
