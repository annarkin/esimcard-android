package ee.nekoko.nlpa2

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.telephony.TelephonyManager
import android.se.omapi.Reader
import android.se.omapi.Session
import android.util.Log
import androidx.annotation.RequiresApi
import java.util.MissingResourceException

/**
 * EsimCard: phone compatibility check (works without the EsimCard module).
 *
 * Runs inside OmapiPlugin's hardware queue, so it never overlaps a connect,
 * profile switch or download. It only reads:
 *  - it reuses the app's persistent per-slot Session (never opens and closes a
 *    throwaway Session — Session.close() calls closeChannels() on some Samsung
 *    firmware and breaks OMAPI until reboot);
 *  - it opens one logical channel to the default ISD-R AID and closes only that
 *    channel with Channel.close().
 *
 * A slot counts as accessible when the request reached the card: the channel
 * opened, or the card/ARA refused it (SecurityException), or the card has no
 * such applet (NoSuchElementException, i.e. an ordinary SIM).
 */
@RequiresApi(Build.VERSION_CODES.P)
object CompatibilityCheck {
    private const val TAG = "CompatibilityCheck"

    /** GSMA SGP.22 default ISD-R AID. */
    private val ISDR_AID: ByteArray =
            "A0000005591010FFFFFFFF8900000100"
                    .chunked(2)
                    .map { it.toInt(16).toByte() }
                    .toByteArray()

    const val STATUS_COMPATIBLE = "compatible"
    const val STATUS_PARTIAL = "partial"
    const val STATUS_BUSY = "busy"

    const val SLOT_ACCESS = "access"
    const val SLOT_NO_CARD = "noCard"
    const val SLOT_BUSY = "busy"
    const val SLOT_FAILED = "failed"

    /**
     * usbHost: the phone can work with USB devices (OTG), so a USB SIM card reader
     * can be used with the app. carrier: network operator name, for support screenshots.
     * Neither needs a permission.
     */
    fun deviceExtras(context: Context?): Map<String, Any> {
        val usbHost =
                try {
                    context?.packageManager?.hasSystemFeature(PackageManager.FEATURE_USB_HOST) == true
                } catch (e: Exception) {
                    false
                }
        val carrier =
                try {
                    (context?.getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager)
                            ?.networkOperatorName
                            ?.trim()
                            .orEmpty()
                } catch (e: Exception) {
                    ""
                }
        return mapOf("usbHost" to usbHost, "carrier" to carrier)
    }

    fun run(
            readers: List<Reader>,
            sessionFor: (String) -> Session?,
    ): Map<String, Any> {
        val simReaders = readers.filter { it.name.startsWith("SIM") }
        val slots = simReaders.map { reader -> reader.name to probe(reader, sessionFor) }

        val status =
                when {
                    slots.any { it.second == SLOT_ACCESS } -> STATUS_COMPATIBLE
                    slots.any { it.second == SLOT_BUSY } -> STATUS_BUSY
                    else -> STATUS_PARTIAL
                }
        return mapOf(
                "status" to status,
                "slots" to slots.map { mapOf("name" to it.first, "state" to it.second) },
        )
    }

    private fun probe(reader: Reader, sessionFor: (String) -> Session?): String {
        return try {
            if (!reader.isSecureElementPresent) return SLOT_NO_CARD
            val session = sessionFor(reader.name) ?: return SLOT_FAILED
            val channel = session.openLogicalChannel(ISDR_AID)
            try {
                channel?.close()
            } catch (e: Exception) {
                Log.w(TAG, "Closing probe channel on ${reader.name} failed", e)
            }
            SLOT_ACCESS
        } catch (e: SecurityException) {
            SLOT_ACCESS
        } catch (e: NoSuchElementException) {
            SLOT_ACCESS
        } catch (e: MissingResourceException) {
            SLOT_BUSY
        } catch (e: Exception) {
            Log.w(TAG, "Probe failed on ${reader.name}", e)
            SLOT_FAILED
        }
    }
}
