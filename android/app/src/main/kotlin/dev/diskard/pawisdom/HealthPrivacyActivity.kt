package dev.diskard.pawisdom

import android.app.Activity
import android.os.Bundle
import android.view.View
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat

/** Explains what Pawisdom reads from Health Connect. Opens without signing in. */
class HealthPrivacyActivity : Activity() {
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        setContentView(R.layout.health_privacy)
        // From Android 15 the page extends behind the system bars and any cutout.
        ViewCompat.setOnApplyWindowInsetsListener(findViewById<View>(R.id.health_privacy)) { page, insets ->
            val edges = insets.getInsets(
                WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout())
            page.setPadding(edges.left, edges.top, edges.right, edges.bottom)
            insets
        }
    }
}
