package dev.diskard.pawisdom

import android.Manifest
import android.app.AlarmManager
import android.app.Instrumentation
import android.app.NotificationManager
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.FileInputStream
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class RestTimerAlarmTest {
    @Test
    fun readRearmsARestWhenNotificationAccessIsGranted() {
        assumeTrue(Build.VERSION.SDK_INT >= 33)
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val context = instrumentation.targetContext
        val owner = "demo-project/rest-alarm-test"
        val session = "read-access-test"
        val key = "deadline/$owner"
        val prefs = context.getSharedPreferences("rest", 0)
        val deadline = System.currentTimeMillis() + 60_000
        val hadPermission = context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        val activity = instrumentation.startActivitySync(
            Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        ) as MainActivity
        val alarm = RestTimer.alarm(context, owner, 0)
        val timer = RestTimer(activity)

        try {
            context.getSystemService(AlarmManager::class.java).cancel(alarm)
            prefs.edit().putString("session/$owner", session)
                .putLong(key, deadline).putLong("announced/$owner", 0).apply()
            shell(
                instrumentation,
                "pm revoke ${context.packageName} ${Manifest.permission.POST_NOTIFICATIONS}",
            )

            assertFalse(read(instrumentation, timer, owner, session)["alerts"] as Boolean)
            assertFalse(hasAlarm(instrumentation, owner))

            shell(
                instrumentation,
                "pm grant ${context.packageName} ${Manifest.permission.POST_NOTIFICATIONS}",
            )
            assertTrue(read(instrumentation, timer, owner, session)["alerts"] as Boolean)
            assertTrue(
                "read did not schedule the pending RestReceiver alarm",
                hasAlarm(instrumentation, owner),
            )

            val notifications = context.getSystemService(NotificationManager::class.java)
            assumeTrue(
                notifications.currentInterruptionFilter == NotificationManager.INTERRUPTION_FILTER_ALL,
            )
            RestReceiver().onReceive(
                context,
                Intent(context, RestReceiver::class.java)
                    .putExtra("owner", owner)
                    .putExtra("deadline", deadline),
            )
            assertEquals(deadline, prefs.getLong("announced/$owner", 0))
            assertEquals(deadline, read(instrumentation, timer, owner, session)["announced"])
        } finally {
            context.getSystemService(AlarmManager::class.java).cancel(alarm)
            context.getSystemService(NotificationManager::class.java).cancel(1)
            prefs.edit().remove("session/$owner").remove(key)
                .remove("announced/$owner").apply()
            shell(
                instrumentation,
                "pm ${if (hadPermission) "grant" else "revoke"} " +
                    "${context.packageName} ${Manifest.permission.POST_NOTIFICATIONS}",
            )
            instrumentation.runOnMainSync { activity.finish() }
        }
    }

    @Suppress("UNCHECKED_CAST")
    private fun read(
        instrumentation: Instrumentation,
        timer: RestTimer,
        owner: String,
        session: String,
    ): Map<String, Any?> {
        val result = ReadResult()
        instrumentation.runOnMainSync {
            timer.onMethodCall(
                MethodCall("read", mapOf("owner" to owner, "session" to session)),
                result,
            )
        }
        check(result.error == null) { result.error ?: "RestTimer read failed" }
        return result.value as Map<String, Any?>
    }

    private fun hasAlarm(instrumentation: Instrumentation, owner: String): Boolean {
        val dump = shell(instrumentation, "dumpsys alarm")
        return dump.contains("fitness-rest://timer/$owner")
    }

    private fun shell(instrumentation: Instrumentation, command: String): String {
        val descriptor = instrumentation.uiAutomation.executeShellCommand(command)
        return FileInputStream(descriptor.fileDescriptor).bufferedReader().use { it.readText() }
    }

    private class ReadResult : MethodChannel.Result {
        var value: Any? = null
        var error: String? = null

        override fun success(result: Any?) {
            value = result
        }

        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
            error = "$errorCode: $errorMessage"
        }

        override fun notImplemented() {
            error = "not implemented"
        }
    }
}
