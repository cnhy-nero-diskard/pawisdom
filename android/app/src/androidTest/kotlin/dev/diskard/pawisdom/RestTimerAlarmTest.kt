package dev.diskard.pawisdom

import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class RestTimerAlarmTest {
    @Test
    fun readRearmsARestWhenAlertAccessIsGranted() {
        val now = 10_000L
        val deadline = 90_000L

        assertNull(restAlarm(deadline, now, enabled = false, exact = false))
        assertEquals(
            RestAlarm(deadline, exact = false),
            restAlarm(deadline, now, enabled = true, exact = false),
        )
        assertEquals(
            RestAlarm(deadline, exact = true),
            restAlarm(deadline, now, enabled = true, exact = true),
        )
        assertNull(restAlarm(now, now, enabled = true, exact = true))
    }
}
