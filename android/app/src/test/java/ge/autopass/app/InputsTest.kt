package ge.autopass.app

import ge.autopass.app.data.Json
import ge.autopass.app.data.PhoneInput
import ge.autopass.app.data.PlateInput
import ge.autopass.app.i18n.Words
import ge.autopass.app.i18n.spokenPhone
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class InputsTest {
    @Test fun phone() {
        assertEquals("995599123456", PhoneInput.api("599 12 34 56"))
        assertEquals("995599123456", PhoneInput.api("+995 599 12 34 56"))
        assertNull(PhoneInput.api("499 12 34 56"))
        assertNull(PhoneInput.api("599 12 34"))
        assertEquals("599 12 34 56", PhoneInput.grouped("+995599123456"))
        assertEquals("599 1", PhoneInput.grouped("5991"))
        assertEquals("599123456", PhoneInput.digits("+995 599 12 34 56"))
        // The cursor after a typed digit stays after it in the grouped text.
        val shown = ge.autopass.app.ui.PhoneGrouping.filter(androidx.compose.ui.text.AnnotatedString("59912"))
        assertEquals("599 12", shown.text.text)
        assertEquals(6, shown.offsetMapping.originalToTransformed(5))
        assertEquals(3, shown.offsetMapping.originalToTransformed(3))
        assertEquals(3, shown.offsetMapping.transformedToOriginal(4))
        assertEquals(5, shown.offsetMapping.transformedToOriginal(6))
        assertEquals("+995 599 12 34 56", spokenPhone("995599123456"))
    }

    @Test fun plate() {
        assertEquals("AB123CD", PlateInput.normalize("ab-123-cd"))
        assertEquals("AB1", PlateInput.normalize("ABC1"))
        assertEquals("AB-123-CD", PlateInput.formatted("AB123CD"))
        assertTrue(PlateInput.valid("AB123CD"))
        assertFalse(PlateInput.valid("AB12CD"))
    }

    @Test fun json() {
        val j = Json.parse("""{"id":"7","n":3,"ok":true,"none":null,"error":{"phone":["bad phone"]},"list":[1,2]}""")
        assertEquals(7, j.int("id"))
        assertEquals("3", j.string("n"))
        assertEquals(true, j.bool("ok"))
        assertNull(j["none"])
        assertEquals("bad phone", j.failureText)
        assertEquals(2, j["list"]!!.array.size)
    }

    @Test fun russianPlural() {
        val w = Words("ru")
        assertEquals("1 мойка", w.washes(1))
        assertEquals("3 мойки", w.washes(3))
        assertEquals("11 моек", w.washes(11))
        assertEquals("1 wash", Words("en").washes(1))
    }
}
