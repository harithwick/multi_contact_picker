package com.harithwick.multi_contact_picker

import android.Manifest
import android.app.Activity
import android.content.ContentResolver
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.ContactsContract
import android.provider.ContactsPickerSessionContract
import android.provider.Settings
import android.telephony.TelephonyManager
import java.util.Locale
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.PluginRegistry
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Reads the device address book for the multi contact picker. It never
 * writes: new contacts are saved by the phone's own Contacts app.
 */
class MultiContactPickerPlugin :
    FlutterPlugin,
    ActivityAware,
    PluginRegistry.RequestPermissionsResultListener,
    PluginRegistry.ActivityResultListener,
    ContactsHostApi {

    private var context: Context? = null
    private var activityBinding: ActivityPluginBinding? = null
    private var pendingPermission: CompletableDeferred<PermissionStatusMessage>? = null
    private var pendingPick: CompletableDeferred<List<ContactMessage>?>? = null
    private var pendingPickField = SystemPickerFieldMessage.CONTACT
    private var pendingCreate: CompletableDeferred<ContactMessage?>? = null
    /** The newest raw contact before the new-contact screen opened. */
    private var rawIdBeforeCreate: Long? = null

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
        binding.addActivityResultListener(this)
    }

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        onAttachedToActivity(binding)

    override fun onDetachedFromActivity() {
        activityBinding?.removeRequestPermissionsResultListener(this)
        activityBinding?.removeActivityResultListener(this)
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
        val region = deviceRegion()
        return withContext(Dispatchers.IO) { ContactsReader(resolver, region).readAll() }
    }

    // The phone's own contact picker, which needs no permission.

    override fun systemPickerSupport(): SystemPickerSupportMessage {
        if (Build.VERSION.SDK_INT >= ANDROID_17) return SystemPickerSupportMessage.MULTIPLE
        val ctx = context ?: return SystemPickerSupportMessage.UNAVAILABLE
        val intent = Intent(Intent.ACTION_PICK, ContactsContract.Contacts.CONTENT_URI)
        return if (intent.resolveActivity(ctx.packageManager) != null) {
            SystemPickerSupportMessage.SINGLE
        } else {
            SystemPickerSupportMessage.UNAVAILABLE
        }
    }

    override suspend fun pickWithSystemPicker(
        field: SystemPickerFieldMessage,
        multiple: Boolean,
        limit: Long,
    ): List<ContactMessage>? {
        val act = activity
            ?: throw FlutterError("no_activity", "The contact picker needs a foreground activity.")
        pendingPick?.let { return it.await() }
        val intent = if (Build.VERSION.SDK_INT >= ANDROID_17) {
            systemPickerIntent(field, multiple, limit)
        } else {
            val uri = when (field) {
                SystemPickerFieldMessage.PHONE -> ContactsContract.CommonDataKinds.Phone.CONTENT_URI
                SystemPickerFieldMessage.EMAIL -> ContactsContract.CommonDataKinds.Email.CONTENT_URI
                SystemPickerFieldMessage.CONTACT -> ContactsContract.Contacts.CONTENT_URI
            }
            Intent(Intent.ACTION_PICK, uri)
        }
        val deferred = CompletableDeferred<List<ContactMessage>?>()
        pendingPick = deferred
        pendingPickField = field
        try {
            act.startActivityForResult(intent, PICK_REQUEST_CODE)
        } catch (e: Exception) {
            pendingPick = null
            throw FlutterError("no_picker", "No app can pick contacts: ${e.message}")
        }
        return deferred.await()
    }

    @android.annotation.TargetApi(ANDROID_17)
    private fun systemPickerIntent(
        field: SystemPickerFieldMessage,
        multiple: Boolean,
        limit: Long,
    ): Intent {
        val fields = when (field) {
            SystemPickerFieldMessage.PHONE ->
                arrayListOf(ContactsContract.CommonDataKinds.Phone.CONTENT_ITEM_TYPE)
            SystemPickerFieldMessage.EMAIL ->
                arrayListOf(ContactsContract.CommonDataKinds.Email.CONTENT_ITEM_TYPE)
            SystemPickerFieldMessage.CONTACT -> arrayListOf(
                ContactsContract.CommonDataKinds.Phone.CONTENT_ITEM_TYPE,
                ContactsContract.CommonDataKinds.Email.CONTENT_ITEM_TYPE,
            )
        }
        return Intent(ContactsPickerSessionContract.ACTION_PICK_CONTACTS).apply {
            putExtra(Intent.EXTRA_USE_SYSTEM_CONTACTS_PICKER, true)
            putStringArrayListExtra(
                ContactsPickerSessionContract.EXTRA_PICK_CONTACTS_REQUESTED_DATA_FIELDS,
                fields,
            )
            // In the phone and email modes, only contacts that have one.
            putExtra(
                ContactsPickerSessionContract.EXTRA_PICK_CONTACTS_MATCH_ALL_DATA_FIELDS,
                field != SystemPickerFieldMessage.CONTACT,
            )
            if (multiple) {
                putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                // The system allows at most 100. A limit of 0 means none was
                // set, so it gets the most the system allows, not 1.
                putExtra(
                    ContactsPickerSessionContract.EXTRA_PICK_CONTACTS_SELECTION_LIMIT,
                    if (limit <= 0) 100 else limit.coerceAtMost(100).toInt(),
                )
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode == CREATE_REQUEST_CODE) {
            onCreateResult(resultCode, data)
            return true
        }
        if (requestCode != PICK_REQUEST_CODE) return false
        val deferred = pendingPick ?: return true
        pendingPick = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            deferred.complete(null)
            return true
        }
        val resolver = requireContext().contentResolver
        val field = pendingPickField
        val region = deviceRegion()
        // Read on a background thread; the grant on the result lasts while
        // this process runs.
        Thread {
            val result = try {
                if (Build.VERSION.SDK_INT >= ANDROID_17) {
                    PickerResultReader(resolver, region).readSession(uri)
                } else {
                    PickerResultReader(resolver, region).readSingle(uri, field)
                }
            } catch (e: Exception) {
                emptyList()
            }
            deferred.complete(result)
        }.start()
        return true
    }

    // The phone's own new-contact screen. The Contacts app saves the contact,
    // so the plugin needs no WRITE_CONTACTS permission.

    private fun insertIntent(prefill: NewContactMessage? = null) =
        Intent(ContactsContract.Intents.Insert.ACTION).apply {
            type = ContactsContract.RawContacts.CONTENT_TYPE
            // Return to the app after saving instead of showing the contact.
            putExtra(EXTRA_FINISH_ON_SAVE, true)
            prefill?.name?.takeIf { it.isNotBlank() }?.let {
                putExtra(ContactsContract.Intents.Insert.NAME, it)
            }
            prefill?.phone?.takeIf { it.isNotBlank() }?.let {
                putExtra(ContactsContract.Intents.Insert.PHONE, it)
            }
            prefill?.email?.takeIf { it.isNotBlank() }?.let {
                putExtra(ContactsContract.Intents.Insert.EMAIL, it)
            }
        }

    override fun canCreateContact(): Boolean {
        val ctx = context ?: return false
        return insertIntent().resolveActivity(ctx.packageManager) != null
    }

    override suspend fun createContact(prefill: NewContactMessage): ContactMessage? {
        val act = activity
            ?: throw FlutterError("no_activity", "The new-contact screen needs a foreground activity.")
        pendingCreate?.let { return it.await() }
        val deferred = CompletableDeferred<ContactMessage?>()
        pendingCreate = deferred
        rawIdBeforeCreate = if (isGranted()) {
            withContext(Dispatchers.IO) {
                try {
                    newestRawContactId(requireContext().contentResolver)
                } catch (e: Exception) {
                    null
                }
            }
        } else {
            null
        }
        try {
            act.startActivityForResult(insertIntent(prefill), CREATE_REQUEST_CODE)
        } catch (e: Exception) {
            pendingCreate = null
            throw FlutterError("no_contacts_app", "No app can create contacts: ${e.message}")
        }
        return deferred.await()
    }

    private fun onCreateResult(resultCode: Int, data: Intent?) {
        val deferred = pendingCreate ?: return
        pendingCreate = null
        val before = rawIdBeforeCreate
        rawIdBeforeCreate = null
        val uri = data?.data
        if (!isGranted()) {
            deferred.complete(null)
            return
        }
        val resolver = requireContext().contentResolver
        val region = deviceRegion()
        Thread {
            val result = try {
                // Google Contacts and some other Contacts apps return no URI,
                // or report a cancel, even after saving. Then look for a raw
                // contact made while the screen was open.
                val id = uri?.takeIf { resultCode == Activity.RESULT_OK }
                    ?.let { contactIdFor(resolver, it) }
                    ?: before?.let { newContactIdSince(resolver, it) }
                id?.let {
                    ContactsReader(resolver, region).readAll(contactId = it).firstOrNull()
                }
            } catch (e: Exception) {
                null
            }
            deferred.complete(result)
        }.start()
    }

    /** The highest raw contact id, or 0 when there are none. */
    private fun newestRawContactId(resolver: ContentResolver): Long {
        resolver.query(
            ContactsContract.RawContacts.CONTENT_URI,
            arrayOf(ContactsContract.RawContacts._ID),
            null,
            null,
            "${ContactsContract.RawContacts._ID} DESC LIMIT 1",
        )?.use { c ->
            if (c.moveToFirst()) return c.getLong(0)
        }
        return 0
    }

    /** The contact behind the newest raw contact added after [rawId]. */
    private fun newContactIdSince(resolver: ContentResolver, rawId: Long): Long? {
        resolver.query(
            ContactsContract.RawContacts.CONTENT_URI,
            arrayOf(ContactsContract.RawContacts.CONTACT_ID),
            "${ContactsContract.RawContacts._ID} > ? AND " +
                "${ContactsContract.RawContacts.DELETED} = 0 AND " +
                "${ContactsContract.RawContacts.CONTACT_ID} IS NOT NULL",
            arrayOf(rawId.toString()),
            "${ContactsContract.RawContacts._ID} DESC LIMIT 1",
        )?.use { c ->
            if (c.moveToFirst() && !c.isNull(0)) return c.getLong(0)
        }
        return null
    }

    /** The aggregate contact id behind a raw contact or contact URI. */
    private fun contactIdFor(resolver: ContentResolver, uri: Uri): Long? {
        val column = if (uri.pathSegments.firstOrNull() == "raw_contacts") {
            ContactsContract.RawContacts.CONTACT_ID
        } else {
            ContactsContract.Contacts._ID
        }
        resolver.query(uri, arrayOf(column), null, null, null)?.use { c ->
            if (c.moveToFirst() && !c.isNull(0)) return c.getLong(0)
        }
        return null
    }

    override fun deviceRegion(): String? {
        val ctx = context
        val telephony = ctx?.getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager
        val region = listOfNotNull(
            telephony?.simCountryIso,
            telephony?.networkCountryIso,
            Locale.getDefault().country,
        ).firstOrNull { it.length == 2 }
        return region?.uppercase(Locale.ROOT)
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
        const val PICK_REQUEST_CODE = 0x4D44
        const val CREATE_REQUEST_CODE = 0x4D45
        const val EXTRA_FINISH_ON_SAVE = "finishActivityOnSaveCompleted"
        const val ANDROID_17 = 37
        const val PREFS = "multi_contact_picker"
        const val KEY_ASKED = "contacts_permission_requested"
    }
}

/** Reads contacts with two queries: one for contacts, one for their phones and emails. */
internal class ContactsReader(
    private val resolver: ContentResolver,
    private val region: String?,
) {

    private class Builder(
        val id: Long,
        val displayName: String,
        val hasPhoto: Boolean,
        val sectionLabel: String?,
        val sortKey: String,
    ) {
        var givenName: String? = null
        var familyName: String? = null
        var organization: String? = null
        val phones = mutableListOf<LabeledValueMessage>()
        val emails = mutableListOf<LabeledValueMessage>()
    }

    /** Every contact, or only [contactId] when given. */
    fun readAll(contactId: Long? = null): List<ContactMessage> {
        val contacts = LinkedHashMap<Long, Builder>()
        val one = contactId?.let { arrayOf(it.toString()) }
        resolver.query(
            ContactsContract.Contacts.CONTENT_URI,
            arrayOf(
                ContactsContract.Contacts._ID,
                ContactsContract.Contacts.DISPLAY_NAME_PRIMARY,
                ContactsContract.Contacts.PHOTO_THUMBNAIL_URI,
                PHONEBOOK_LABEL,
                PHONEBOOK_BUCKET,
            ),
            one?.let { "${ContactsContract.Contacts._ID} = ?" },
            one,
            // The order the phone's own Contacts app uses for this language.
            ContactsContract.Contacts.SORT_KEY_PRIMARY,
        )?.use { c ->
            val idCol = c.getColumnIndexOrThrow(ContactsContract.Contacts._ID)
            val nameCol = c.getColumnIndexOrThrow(ContactsContract.Contacts.DISPLAY_NAME_PRIMARY)
            val photoCol = c.getColumnIndexOrThrow(ContactsContract.Contacts.PHOTO_THUMBNAIL_URI)
            val labelCol = c.getColumnIndex(PHONEBOOK_LABEL)
            val bucketCol = c.getColumnIndex(PHONEBOOK_BUCKET)
            var row = 0
            while (c.moveToNext()) {
                val id = c.getLong(idCol)
                val label = if (labelCol >= 0) c.getString(labelCol)?.takeIf { it.isNotBlank() } else null
                val bucket = if (bucketCol >= 0 && !c.isNull(bucketCol)) c.getInt(bucketCol) else 9999
                // Bucket first so every letter's contacts stay together.
                val sortKey = "%04d%07d".format(Locale.ROOT, bucket, row++)
                contacts[id] = Builder(id, c.getString(nameCol) ?: "", !c.isNull(photoCol), label, sortKey)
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
                ContactsContract.Data.DATA4,
            ),
            "${ContactsContract.Data.MIMETYPE} IN (?, ?, ?, ?)" +
                (if (one != null) " AND ${ContactsContract.Data.CONTACT_ID} = ?" else ""),
            arrayOf(
                ContactsContract.CommonDataKinds.Phone.CONTENT_ITEM_TYPE,
                ContactsContract.CommonDataKinds.Email.CONTENT_ITEM_TYPE,
                ContactsContract.CommonDataKinds.StructuredName.CONTENT_ITEM_TYPE,
                ContactsContract.CommonDataKinds.Organization.CONTENT_ITEM_TYPE,
            ) + (one ?: emptyArray()),
            // Keep the order the user entered values in.
            "${ContactsContract.Data._ID} ASC",
        )?.use { c ->
            val idCol = c.getColumnIndexOrThrow(ContactsContract.Data.CONTACT_ID)
            val typeCol = c.getColumnIndexOrThrow(ContactsContract.Data.MIMETYPE)
            val d1 = c.getColumnIndexOrThrow(ContactsContract.Data.DATA1)
            val d2 = c.getColumnIndexOrThrow(ContactsContract.Data.DATA2)
            val d3 = c.getColumnIndexOrThrow(ContactsContract.Data.DATA3)
            val d4 = c.getColumnIndexOrThrow(ContactsContract.Data.DATA4)
            while (c.moveToNext()) {
                val b = contacts[c.getLong(idCol)] ?: continue
                when (c.getString(typeCol)) {
                    ContactsContract.CommonDataKinds.Phone.CONTENT_ITEM_TYPE -> {
                        val number = c.getString(d1)?.trim().orEmpty()
                        if (number.isNotEmpty() && b.phones.none { it.value == number }) {
                            b.phones += LabeledValueMessage(
                                number,
                                phoneLabel(c.getInt(d2), c.getString(d3)),
                                // DATA4 is the number in E.164, when Android worked it out.
                                c.getString(d4) ?: toE164(number, region),
                            )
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
                sectionLabel = it.sectionLabel,
                sortKey = it.sortKey,
            )
        }
    }

    companion object {
        // The index letter and bucket the Contacts app uses. These columns
        // are public in the provider but hidden from the SDK.
        const val PHONEBOOK_LABEL = "phonebook_label"
        const val PHONEBOOK_BUCKET = "phonebook_bucket"

        fun toE164(number: String, region: String?): String? {
            if (number.trim().startsWith("+")) {
                val digits = number.filter { it.isDigit() }
                return if (digits.length in 7..15) "+$digits" else null
            }
            // Local numbers are left to the Dart side, which uses the same
            // rules on both platforms. PhoneNumberUtils accepts numbers that
            // can't exist, such as 0412 345 678 in the US as +10412345678.
            return null
        }

        fun phoneLabel(type: Int, custom: String?): String? = when (type) {
            ContactsContract.CommonDataKinds.Phone.TYPE_MOBILE -> "mobile"
            ContactsContract.CommonDataKinds.Phone.TYPE_HOME -> "home"
            ContactsContract.CommonDataKinds.Phone.TYPE_WORK -> "work"
            ContactsContract.CommonDataKinds.Phone.TYPE_MAIN -> "main"
            ContactsContract.CommonDataKinds.Phone.TYPE_OTHER -> "other"
            ContactsContract.CommonDataKinds.Phone.TYPE_CUSTOM -> custom
            else -> null
        }

        fun emailLabel(type: Int, custom: String?): String? = when (type) {
            ContactsContract.CommonDataKinds.Email.TYPE_HOME -> "home"
            ContactsContract.CommonDataKinds.Email.TYPE_WORK -> "work"
            ContactsContract.CommonDataKinds.Email.TYPE_OTHER -> "other"
            ContactsContract.CommonDataKinds.Email.TYPE_CUSTOM -> custom
            else -> null
        }
    }
}

/** Reads what the user chose in the phone's own contact picker. */
internal class PickerResultReader(
    private val resolver: ContentResolver,
    private val region: String?,
) {
    private class Picked(val id: String, val name: String) {
        val phones = mutableListOf<LabeledValueMessage>()
        val emails = mutableListOf<LabeledValueMessage>()
    }

    /** Android 17: a session of rows in the ContactsContract.Data layout. */
    fun readSession(uri: Uri): List<ContactMessage> {
        val full = arrayOf(
            ContactsContract.Contacts.LOOKUP_KEY,
            ContactsContract.Contacts.DISPLAY_NAME_PRIMARY,
            ContactsContract.Data.MIMETYPE,
            ContactsContract.Data.DATA1,
            ContactsContract.Data.DATA2,
            ContactsContract.Data.DATA3,
            ContactsContract.Data.DATA4,
        )
        // The session only promises the columns in Google's sample; ask for
        // labels too and fall back if it refuses.
        val cursor = try {
            resolver.query(uri, full, null, null, null)
        } catch (e: Exception) {
            resolver.query(uri, full.copyOfRange(0, 4), null, null, null)
        }
        val picked = LinkedHashMap<String, Picked>()
        cursor?.use { c ->
            val keyCol = c.getColumnIndex(ContactsContract.Contacts.LOOKUP_KEY)
            val nameCol = c.getColumnIndex(ContactsContract.Contacts.DISPLAY_NAME_PRIMARY)
            val typeCol = c.getColumnIndex(ContactsContract.Data.MIMETYPE)
            val d1 = c.getColumnIndex(ContactsContract.Data.DATA1)
            val d2 = c.getColumnIndex(ContactsContract.Data.DATA2)
            val d3 = c.getColumnIndex(ContactsContract.Data.DATA3)
            val d4 = c.getColumnIndex(ContactsContract.Data.DATA4)
            fun str(col: Int) = if (col >= 0) c.getString(col) else null
            fun int(col: Int) = if (col >= 0 && !c.isNull(col)) c.getInt(col) else 0
            while (c.moveToNext()) {
                val key = str(keyCol) ?: continue
                val p = picked.getOrPut(key) { Picked(key, str(nameCol).orEmpty()) }
                val value = str(d1)?.trim().orEmpty()
                if (value.isEmpty()) continue
                when (str(typeCol)) {
                    ContactsContract.CommonDataKinds.Phone.CONTENT_ITEM_TYPE ->
                        if (p.phones.none { it.value == value }) {
                            p.phones += LabeledValueMessage(
                                value,
                                ContactsReader.phoneLabel(int(d2), str(d3)),
                                str(d4) ?: ContactsReader.toE164(value, region),
                            )
                        }
                    ContactsContract.CommonDataKinds.Email.CONTENT_ITEM_TYPE ->
                        if (p.emails.none { it.value.equals(value, true) }) {
                            p.emails += LabeledValueMessage(
                                value,
                                ContactsReader.emailLabel(int(d2), str(d3)),
                            )
                        }
                }
            }
        }
        return picked.values.map { it.toMessage() }
    }

    /** Android 16 and older: ACTION_PICK returns one contact, phone or email row. */
    fun readSingle(uri: Uri, field: SystemPickerFieldMessage): List<ContactMessage> {
        val projection = when (field) {
            SystemPickerFieldMessage.CONTACT -> arrayOf(
                ContactsContract.Contacts.LOOKUP_KEY,
                ContactsContract.Contacts.DISPLAY_NAME_PRIMARY,
            )
            else -> arrayOf(
                ContactsContract.Data.LOOKUP_KEY,
                ContactsContract.Data.DISPLAY_NAME_PRIMARY,
                ContactsContract.Data.DATA1,
                ContactsContract.Data.DATA2,
                ContactsContract.Data.DATA3,
                ContactsContract.Data.DATA4,
            )
        }
        resolver.query(uri, projection, null, null, null)?.use { c ->
            if (!c.moveToFirst()) return emptyList()
            val p = Picked(c.getString(0) ?: uri.toString(), c.getString(1).orEmpty())
            if (field != SystemPickerFieldMessage.CONTACT) {
                val value = c.getString(2)?.trim().orEmpty()
                val type = if (c.isNull(3)) 0 else c.getInt(3)
                if (value.isNotEmpty()) {
                    if (field == SystemPickerFieldMessage.PHONE) {
                        p.phones += LabeledValueMessage(
                            value,
                            ContactsReader.phoneLabel(type, c.getString(4)),
                            c.getString(5) ?: ContactsReader.toE164(value, region),
                        )
                    } else {
                        p.emails += LabeledValueMessage(value, ContactsReader.emailLabel(type, c.getString(4)))
                    }
                }
            }
            return listOf(p.toMessage())
        }
        return emptyList()
    }

    private fun Picked.toMessage() = ContactMessage(
        id = id,
        displayName = name,
        phones = phones,
        emails = emails,
        hasThumbnail = false,
    )
}
