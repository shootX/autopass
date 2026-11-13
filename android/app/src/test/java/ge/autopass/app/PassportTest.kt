package ge.autopass.app

import ge.autopass.app.data.CatalogRow
import ge.autopass.app.data.PassportMatch
import ge.autopass.app.data.PassportParser
import ge.autopass.app.data.VinCode
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class PassportTest {
    @Test fun readsPassportQr() {
        val scan = PassportParser.qr("kx074xk/AJA8980191/SUBARU CROSSTREK  SPORT")!!
        assertEquals("KX074XK", scan.plate)
        assertEquals("SUBARU CROSSTREK SPORT", scan.makeModel)
        assertNull(PassportParser.qr("https://autopass.ge/qr/123"))
        assertNull(PassportParser.qr("ABC/123/BMW"))
    }

    @Test fun vinCheckDigit() {
        assertTrue(VinCode.checkDigitOK("1M8GDM9AXKP042788"))
        // European VINs carry no check digit.
        assertFalse(VinCode.checkDigitOK("WF0XXXGCDX1234567"))
        assertTrue(VinCode.valid("WF0XXXGCDX1234567"))
        assertFalse(VinCode.valid("ABCDEFGHJKLMNPRST"))
    }

    @Test fun findsVinInText() {
        assertEquals("1M8GDM9AXKP042788", VinCode.find(listOf("E 1M8GDM9AXKP042788")))
        // Split by OCR, and an O read for a zero.
        assertEquals("1M8GDM9AXKP042788", VinCode.find(listOf("1M8GDM9 AXKPO42788")))
        // The field label stuck to the front.
        assertEquals("WF0XXXGCDX1234567", VinCode.find(listOf("EWF0XXXGCDX1234567")))
        assertNull(VinCode.find(listOf("NO VIN HERE")))
    }

    @Test fun matchesCatalog() {
        val brands = listOf(CatalogRow(1, "Land Rover", "local"), CatalogRow(2, "Subaru", "local"), CatalogRow(3, "Mercedes-Benz", "local"))
        assertEquals(2, PassportMatch.best(brands, "SUBARU CROSSTREK SPORT", emptyList())?.id)
        assertEquals(3, PassportMatch.best(brands, "MERCEDES BENZ", emptyList())?.id)
        assertEquals(1, PassportMatch.best(brands, null, listOf("AA123AA", "LAND ROVER DISCOVERY"))?.id)
        assertEquals("CROSSTREK SPORT", PassportMatch.remainder("SUBARU CROSSTREK SPORT", "Subaru"))
        assertEquals("E 200", PassportMatch.remainder("MERCEDES BENZ E 200", "Mercedes-Benz"))
    }
}
