package ge.autopass.app

import ge.autopass.app.data.InviteLink
import ge.autopass.app.data.PinHash
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class QuickUnlockTest {
    @Test fun pinHash() {
        val stored = PinHash.make("1234")
        assertTrue(PinHash.matches(stored, "1234"))
        assertFalse(PinHash.matches(stored, "1235"))
        assertFalse(PinHash.matches(null, "1234"))
        assertFalse(PinHash.matches("broken", "1234"))
        // A fresh salt each time: the same PIN never stores the same text.
        assertNotEquals(stored, PinHash.make("1234"))
    }

    @Test fun inviteLink() {
        val token = "AbCdEfGhIjKlMnOpQrSt_-"
        assertEquals(token, InviteLink.token("https://autopass.ge/i/$token"))
        assertEquals(token, InviteLink.token("autopass://login?t=$token"))
        assertNull(InviteLink.token("https://autopass.ge/ref/ABCDE"))
        assertNull(InviteLink.token("https://evil.example/i/$token"))
        assertNull(InviteLink.token("http://autopass.ge/i/$token"))
        assertNull(InviteLink.token("https://autopass.ge/i/short"))
        assertNull(InviteLink.token("https://autopass.ge/i/$token/extra"))
    }
}
