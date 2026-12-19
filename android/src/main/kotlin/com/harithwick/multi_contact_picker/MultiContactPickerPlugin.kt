package com.harithwick.multi_contact_picker

import android.Manifest
import android.app.Activity
import android.content.ContentResolver
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.ContactsContract
import android.provider.Settings
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.PluginRegistry
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Reads the device address book for the multi contact picker. Read-only. */
class MultiContactPickerPlugin :
    FlutterPlugin,
    ActivityAware,
    PluginRegistry.RequestPermissionsResultListener,
    ContactsHostApi {

    private var context: Context? = null
    private var activityBinding: ActivityPluginBinding? = null
    private var pendingPermission: CompletableDeferred<PermissionStatusMessage>? = null

    // FlutterPlugin

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        ContactsHostApi.setUp(binding.binaryMessenger, this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        ContactsHostApi.setUp(binding.binaryMessenger, null)
        context = null
    }

    // ActivityAware

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityBinding = binding
        binding.addRequestPermissionsResultListener(this)
    }

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivity() {
        activityBinding?.removeRequestPermissionsResultListener(this)
        activityBinding = null
    }

    private val activity: Activity? get() = activityBinding?.activity

    // Permissions

    private val prefs
        get() = requireContext().getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun requireContext(): Context =
        context ?: throw FlutterError("no_context", "The plugin is not attached to an engine.")

    private fun isGranted(): Boolean =
        requireContext().checkSelfPermission(Manifest.permission.READ_CONTACTS) ==
            PackageManager.PERMISSION_GRANTED

    override fun checkPermission(): PermissionStatusMessage {
        if (isGranted()) return PermissionStatusMessage.GRANTED
        val act = activity ?: return PermissionStatusMessage.DENIED
        // Android only reports "don't ask again" indirectly: the app has asked
        // before and the system no longer wants a rationale shown.
        val askedBefore = prefs.getBoolean(KEY_ASKED, false)
        val rationale = act.shouldShowRequestPermissionRationale(Manifest.permission.READ_CONTACTS)
        return if (askedBefore && !rationale) {
            PermissionStatusMessage.PERMANENTLY_DENIED
        } else {
            PermissionStatusMessage.DENIED
        }
    }

    override suspend fun requestPermission(): PermissionStatusMessage {
        if (isGranted()) return PermissionStatusMessage.GRANTED
        val act = activity
            ?: throw FlutterError("no_activity", "Contacts permission needs a foreground activity.")
        pendingPermission?.let { return it.await() }
        val deferred = CompletableDeferred<PermissionStatusMessage>()
        pendingPermission = deferred
        act.requestPermissions(arrayOf(Manifest.permission.READ_CONTACTS), REQUEST_CODE)
        return deferred.await()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != REQUEST_CODE) return false
        val deferred = pendingPermission ?: return true
        pendingPermission = null
        // An empty result means the request was cancelled (for example by a
        // configuration change), so the prompt was not really answered.
        if (grantResults.isNotEmpty()) prefs.edit().putBoolean(KEY_ASKED, true).apply()
        deferred.complete(
            if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                PermissionStatusMessage.GRANTED
            } else {
                checkPermission()
            },
        )
        return true
    }

    override fun openSettings(): Boolean {
        val ctx = activity ?: context ?: return false
        return try {
            val intent = Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", ctx.packageName, null),
            )
            if (ctx !is Activity) intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            ctx.startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }

    override suspend fun presentLimitedAccessPicker(): Boolean = false

    // Contacts

    override suspend fun getContacts(): List<ContactMessage> {
        if (!isGranted()) {
            throw FlutterError("permission_denied", "READ_CONTACTS has not been granted.")
        }
        val resolver = requireContext().contentResolver
        return withContext(Dispatchers.IO) { ContactsReader(resolver).readAll() }
    }

    override suspend fun getThumbnail(id: String): ByteArray? {
        if (!isGranted()) return null
        val contactId = id.toLongOrNull() ?: return null
        val resolver = requireContext().contentResolver
        return withContext(Dispatchers.IO) {
            val uri = ContentUris.withAppendedId(ContactsContract.Contacts.CONTENT_URI, contactId)
            ContactsContract.Contacts.openContactPhotoInputStream(resolver, uri, false)
                ?.use { it.readBytes() }
        }
    }

    private companion object {
        const val REQUEST_CODE = 0x4D43 // "MC"
        const val PREFS = "multi_contact_picker"
        const val KEY_ASKED = "contacts_permission_requested"
    }
}

/** Reads contacts with two queries: one for contacts, one for their phones and emails. */
internal class ContactsReader(private val resolver: ContentResolver) {

    private class Builder(val id: Long, val displayName: String, val hasPhoto: Boolean) {
        var givenName: String? = null
        var familyName: String? = null
        var organization: String? = null
        val phones = mutableListOf<LabeledValueMessage>()
        val emails = mutableListOf<LabeledValueMessage>()
    }

    fun readAll(): List<ContactMessage> {
        val contacts = LinkedHashMap<Long, Builder>()
        resolver.query(
            ContactsContract.Contacts.CONTENT_URI,
            arrayOf(
                ContactsContract.Contacts._ID,
                ContactsContract.Contacts.DISPLAY_NAME_PRIMARY,
                ContactsContract.Contacts.PHOTO_THUMBNAIL_URI,
            ),
            null,
            null,
            null,
        )?.use { c ->
            val idCol = c.getColumnIndexOrThrow(ContactsContract.Contacts._ID)
            val nameCol = c.getColumnIndexOrThrow(ContactsContract.Contacts.DISPLAY_NAME_PRIMARY)
            val photoCol = c.getColumnIndexOrThrow(ContactsContract.Contacts.PHOTO_THUMBNAIL_URI)
            while (c.moveToNext()) {
                val id = c.getLong(idCol)
                contacts[id] = Builder(id, c.getString(nameCol) ?: "", !c.isNull(photoCol))
            }
        }
        if (contacts.isEmpty()) return emptyList()

        resolver.query(
            ContactsContract.Data.CONTENT_URI,
            arrayOf(
                ContactsContract.Data.CONTACT_ID,
                ContactsContract.Data.MIMETYPE,
                ContactsContract.Data.DATA1,
                ContactsContract.Data.DATA2,
                ContactsContract.Data.DATA3,
            ),
            "${ContactsContract.Data.MIMETYPE} IN (?, ?, ?, ?)",
            arrayOf(
                ContactsContract.CommonDataKinds.Phone.CONTENT_ITEM_TYPE,
                ContactsContract.CommonDataKinds.Email.CONTENT_ITEM_TYPE,
                ContactsContract.CommonDataKinds.StructuredName.CONTENT_ITEM_TYPE,
                ContactsContract.CommonDataKinds.Organization.CONTENT_ITEM_TYPE,
            ),
            // Keep the order the user entered values in.
            "${ContactsContract.Data._ID} ASC",
        )?.use { c ->
            val idCol = c.getColumnIndexOrThrow(ContactsContract.Data.CONTACT_ID)
            val typeCol = c.getColumnIndexOrThrow(ContactsContract.Data.MIMETYPE)
            val d1 = c.getColumnIndexOrThrow(ContactsContract.Data.DATA1)
            val d2 = c.getColumnIndexOrThrow(ContactsContract.Data.DATA2)
            val d3 = c.getColumnIndexOrThrow(ContactsContract.Data.DATA3)
            while (c.moveToNext()) {
                val b = contacts[c.getLong(idCol)] ?: continue
                when (c.getString(typeCol)) {
                    ContactsContract.CommonDataKinds.Phone.CONTENT_ITEM_TYPE -> {
                        val number = c.getString(d1)?.trim().orEmpty()
                        if (number.isNotEmpty() && b.phones.none { it.value == number }) {
                            b.phones += LabeledValueMessage(number, phoneLabel(c.getInt(d2), c.getString(d3)))
                        }
                    }
                    ContactsContract.CommonDataKinds.Email.CONTENT_ITEM_TYPE -> {
                        val email = c.getString(d1)?.trim().orEmpty()
                        if (email.isNotEmpty() && b.emails.none { it.value.equals(email, true) }) {
                            b.emails += LabeledValueMessage(email, emailLabel(c.getInt(d2), c.getString(d3)))
                        }
                    }
                    ContactsContract.CommonDataKinds.StructuredName.CONTENT_ITEM_TYPE -> {
                        // DATA2 = given name, DATA3 = family name.
                        b.givenName = b.givenName ?: c.getString(d2)
                        b.familyName = b.familyName ?: c.getString(d3)
                    }
                    ContactsContract.CommonDataKinds.Organization.CONTENT_ITEM_TYPE -> {
                        b.organization = b.organization ?: c.getString(d1)
                    }
                }
            }
        }

        return contacts.values.map {
            ContactMessage(
                id = it.id.toString(),
                displayName = it.displayName,
                givenName = it.givenName,
                familyName = it.familyName,
                organization = it.organization,
                phones = it.phones,
                emails = it.emails,
                hasThumbnail = it.hasPhoto,
            )
        }
    }

    private fun phoneLabel(type: Int, custom: String?): String? = when (type) {
        ContactsContract.CommonDataKinds.Phone.TYPE_MOBILE -> "mobile"
        ContactsContract.CommonDataKinds.Phone.TYPE_HOME -> "home"
        ContactsContract.CommonDataKinds.Phone.TYPE_WORK -> "work"
        ContactsContract.CommonDataKinds.Phone.TYPE_MAIN -> "main"
        ContactsContract.CommonDataKinds.Phone.TYPE_OTHER -> "other"
        ContactsContract.CommonDataKinds.Phone.TYPE_CUSTOM -> custom
        else -> null
    }

    private fun emailLabel(type: Int, custom: String?): String? = when (type) {
        ContactsContract.CommonDataKinds.Email.TYPE_HOME -> "home"
        ContactsContract.CommonDataKinds.Email.TYPE_WORK -> "work"
        ContactsContract.CommonDataKinds.Email.TYPE_OTHER -> "other"
        ContactsContract.CommonDataKinds.Email.TYPE_CUSTOM -> custom
        else -> null
    }
}
