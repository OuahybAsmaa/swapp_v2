package com.example.swapp_v2

import android.Manifest
import android.content.pm.PackageManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.zebra.rfid.api3.*
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity(),
    Readers.RFIDReaderEventHandler,
    RfidEventsListener {

    companion object {
        const val METHOD_CHANNEL = "com.example.swapp_v2/rfid"
        const val EVENT_CHANNEL  = "com.example.swapp_v2/rfid_events"
    }

    private var readersBluetooth: Readers? = null
    private var availableRFIDReaderList: MutableList<ReaderDevice> = mutableListOf()
    private var rfidReader: RFIDReader? = null
    private var eventSink: EventChannel.EventSink? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile private var singleReadResult: MethodChannel.Result? = null
    @Volatile private var singleReadDone = false
    @Volatile private var inventoryRunning = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_CONNECT)
            != PackageManager.PERMISSION_GRANTED) {
            ActivityCompat.requestPermissions(
                this,
                arrayOf(
                    Manifest.permission.BLUETOOTH_CONNECT,
                    Manifest.permission.BLUETOOTH_SCAN
                ),
                1001
            )
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            METHOD_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                // ── Exercice 2 — inchangé ──
                "getAvailableReaders" -> getAvailableReaders(result)
                "connect"            -> connect(call.argument("readerName")!!, result)
                "disconnect"         -> disconnect(result)
                "readSingleTag"      -> readSingleTag(result)
                "writeTag"           -> writeTag(
                    call.argument("tagId")!!,
                    call.argument("data")!!,
                    result
                )
                // ── Exercice 3 ──
                "getBatteryLevel"     -> getBatteryLevel(result)
                "startInventory"      -> startInventory(result)
                "stopInventory"       -> stopInventory(result)
                // ── Ajout 1 : configureMemoryBank ──
                "configureMemoryBank" -> configureMemoryBank(
                    call.argument("memoryBank")!!,
                    result
                )
                else -> result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            EVENT_CHANNEL
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                eventSink = events
            }
            override fun onCancel(arguments: Any?) {
                eventSink = null
            }
        })
    }

    // ════════════════════════════════════════
    // Exercice 2 — INCHANGÉ
    // ════════════════════════════════════════
    private fun getAvailableReaders(result: MethodChannel.Result) {
        Thread {
            try {
                availableRFIDReaderList.clear()
                try { Readers.deattach(this@MainActivity) } catch (_: Throwable) {}
                try { readersBluetooth?.Dispose() } catch (_: Throwable) {}
                readersBluetooth = null
                Thread.sleep(500)
                readersBluetooth = Readers(applicationContext, ENUM_TRANSPORT.BLUETOOTH)
                val found = readersBluetooth!!.GetAvailableRFIDReaderList()
                found?.forEach { availableRFIDReaderList.add(it) }
                val list = availableRFIDReaderList.map { device ->
                    mapOf(
                        "name"    to (device.name    ?: "Inconnu"),
                        "address" to (device.address ?: "N/A")
                    )
                }
                mainHandler.post { result.success(list) }
            } catch (e: Throwable) {
                mainHandler.post { result.error("READERS_ERROR", e.message ?: "Erreur", null) }
            }
        }.start()
    }

    private fun connect(readerName: String, result: MethodChannel.Result) {
        Thread {
            try {
                try {
                    rfidReader?.Events?.removeEventsListener(this@MainActivity)
                    rfidReader?.disconnect()
                    rfidReader = null
                    Thread.sleep(300)
                } catch (_: Throwable) {}

                val device = availableRFIDReaderList.find { it.name == readerName }
                    ?: run {
                        mainHandler.post { result.error("NOT_FOUND", "Introuvable: $readerName", null) }
                        return@Thread
                    }

                rfidReader = device.rfidReader
                rfidReader!!.connect()
                rfidReader!!.Events.addEventsListener(this@MainActivity)
                rfidReader!!.Events.setTagReadEvent(true)
                rfidReader!!.Events.setReaderDisconnectEvent(true)

                try {
                    val startTrigger = rfidReader!!.Config.getStartTrigger()
                    val stopTrigger  = rfidReader!!.Config.getStopTrigger()
                    startTrigger?.triggerType = START_TRIGGER_TYPE.START_TRIGGER_TYPE_IMMEDIATE
                    stopTrigger?.triggerType  = STOP_TRIGGER_TYPE.STOP_TRIGGER_TYPE_IMMEDIATE
                    rfidReader!!.Config.setStartTrigger(startTrigger)
                    rfidReader!!.Config.setStopTrigger(stopTrigger)
                } catch (e: Throwable) {
                    android.util.Log.e("RFID_DEBUG", "Trigger config erreur: ${e.message}")
                }

                mainHandler.post { result.success("Connecté à $readerName") }
            } catch (e: Throwable) {
                mainHandler.post { result.error("CONNECT_ERROR", e.message ?: "Erreur", null) }
            }
        }.start()
    }

    private fun disconnect(result: MethodChannel.Result) {
        Thread {
            try {
                inventoryRunning = false
                rfidReader?.Events?.removeEventsListener(this@MainActivity)
                rfidReader?.disconnect()
                rfidReader = null
                mainHandler.post { result.success("Déconnecté") }
            } catch (e: Throwable) {
                mainHandler.post { result.error("DISCONNECT_ERROR", e.message ?: "Erreur", null) }
            }
        }.start()
    }

    private fun readSingleTag(result: MethodChannel.Result) {
        Thread {
            try {
                if (rfidReader == null) {
                    mainHandler.post { result.error("NOT_CONNECTED", "Non connecté", null) }
                    return@Thread
                }
                if (singleReadResult != null) {
                    mainHandler.post { result.error("BUSY", "Scan déjà en cours", null) }
                    return@Thread
                }
                singleReadResult = result
                singleReadDone   = false
                var waited = 0
                while (!singleReadDone && waited < 300) {
                    Thread.sleep(100)
                    waited++
                }
                try { rfidReader!!.Actions.Inventory.stop() } catch (_: Throwable) {}
                if (!singleReadDone) {
                    singleReadResult = null
                    mainHandler.post {
                        result.error("TIMEOUT", "Timeout — appuyez sur le bouton TC52", null)
                    }
                }
            } catch (e: Throwable) {
                singleReadResult = null
                mainHandler.post { result.error("READ_ERROR", e.message ?: "Erreur", null) }
            }
        }.start()
    }

    private fun writeTag(tagId: String, data: String, result: MethodChannel.Result) {
        Thread {
            try {
                if (rfidReader == null) {
                    mainHandler.post { result.error("NOT_CONNECTED", "Non connecté", null) }
                    return@Thread
                }
                try { rfidReader!!.Actions.Inventory.stop(); Thread.sleep(1000) } catch (_: Throwable) {}
                val dataBytes = mutableListOf<Byte>()
                var i = 0
                while (i < data.length - 1) {
                    dataBytes.add(data.substring(i, i + 2).toInt(16).toByte())
                    i += 2
                }
                val bytesArray = dataBytes.toByteArray()
                val wordCount  = bytesArray.size / 2
                val writeParams = rfidReader!!.Actions.TagAccess.WriteAccessParams()
                writeParams.accessPassword = 0
                writeParams.memoryBank     = MEMORY_BANK.MEMORY_BANK_EPC
                writeParams.offset         = 2
                writeParams.writeData      = bytesArray
                try {
                    val field = writeParams.javaClass.getDeclaredField("m_nWriteDataLength")
                    field.isAccessible = true
                    field.set(writeParams, wordCount)
                } catch (_: Throwable) {}
                rfidReader!!.Actions.TagAccess.writeWait(tagId, writeParams, null, null)
                mainHandler.post { result.success("Tag écrit avec succès") }
            } catch (e: InvalidUsageException) {
                mainHandler.post { result.error("WRITE_ERROR", "Erreur: ${e.info}", null) }
            } catch (e: OperationFailureException) {
                mainHandler.post { result.error("WRITE_ERROR", "Écriture échouée — gardez la puce proche", null) }
            } catch (e: Throwable) {
                mainHandler.post { result.error("WRITE_ERROR", e.message ?: "Erreur", null) }
            }
        }.start()
    }

    // ════════════════════════════════════════
    // Exercice 3 — startInventory INCHANGÉ
    // ════════════════════════════════════════
    private fun startInventory(result: MethodChannel.Result) {
        Thread {
            try {
                if (rfidReader == null) {
                    mainHandler.post { result.error("NOT_CONNECTED", "Non connecté", null) }
                    return@Thread
                }
                if (inventoryRunning) {
                    mainHandler.post { result.error("ALREADY_RUNNING", "Inventaire déjà en cours", null) }
                    return@Thread
                }
                inventoryRunning = true
                rfidReader!!.Actions.Inventory.perform()
                android.util.Log.d("RFID_DEBUG", "▶️ Inventaire démarré")
                mainHandler.post { result.success("Inventaire démarré") }
            } catch (e: Throwable) {
                inventoryRunning = false
                mainHandler.post { result.error("INVENTORY_ERROR", e.message ?: "Erreur", null) }
            }
        }.start()
    }

    // ════════════════════════════════════════
    // Exercice 3 — stopInventory INCHANGÉ
    // ════════════════════════════════════════
    private fun stopInventory(result: MethodChannel.Result) {
        Thread {
            try {
                inventoryRunning = false
                rfidReader?.Actions?.Inventory?.stop()
                android.util.Log.d("RFID_DEBUG", "⏹️ Inventaire arrêté")
                mainHandler.post { result.success("Inventaire arrêté") }
            } catch (e: Throwable) {
                mainHandler.post { result.error("INVENTORY_ERROR", e.message ?: "Erreur", null) }
            }
        }.start()
    }

    // ════════════════════════════════════════
    // Ajout 3 : getBatteryLevel — vraie implémentation
    // ════════════════════════════════════════
    private fun getBatteryLevel(result: MethodChannel.Result) {
        Thread {
            try {
                if (rfidReader == null) {
                    mainHandler.post { result.success(-1) }
                    return@Thread
                }
                var batteryLevel = -1
                try {
                    val batteryStats = rfidReader!!.Config.getBatteryStats()
                    val field = batteryStats?.javaClass?.getDeclaredField("percentage")
                    field?.isAccessible = true
                    val value = field?.get(batteryStats)
                    if (value is Int && value in 0..100) {
                        batteryLevel = value
                    }
                    android.util.Log.d("RFID_DEBUG", "🔋 Batterie: $batteryLevel%")
                } catch (e: Throwable) {
                    android.util.Log.e("RFID_DEBUG", "getBatteryStats erreur: ${e.message}")
                }
                mainHandler.post { result.success(batteryLevel) }
            } catch (e: Throwable) {
                android.util.Log.e("RFID_DEBUG", "getBatteryLevel erreur: ${e.message}")
                mainHandler.post { result.success(-1) }
            }
        }.start()
    }

    // ════════════════════════════════════════
    // Ajout 2 : configureMemoryBank
    // ════════════════════════════════════════
    private fun configureMemoryBank(memoryBank: String, result: MethodChannel.Result) {
        Thread {
            try {
                if (rfidReader == null) {
                    mainHandler.post { result.error("NOT_CONNECTED", "Non connecté", null) }
                    return@Thread
                }
                android.util.Log.d("RFID_DEBUG", "⚙️ Configuration banque: $memoryBank")
                try {
                    val tagFieldClass = Class.forName("com.zebra.rfid.api3.TAG_FIELD")
                    val settings = rfidReader!!.Config.getTagStorageSettings()
                    val fieldName = when (memoryBank.uppercase()) {
                        "NONE"     -> "ALL_TAG_FIELDS"
                        "EPC"      -> "PC"
                        "TID"      -> "TID"
                        "USER"     -> "USER"
                        "RESERVED" -> "ALL_TAG_FIELDS"
                        "TAMPER"   -> "ALL_TAG_FIELDS"
                        else       -> "ALL_TAG_FIELDS"
                    }
                    val tagFieldValue = tagFieldClass.getField(fieldName).get(null)
                    val setMethod = settings?.javaClass?.getMethod("setTagFields", tagFieldClass)
                    setMethod?.invoke(settings, tagFieldValue)
                    rfidReader!!.Config.setTagStorageSettings(settings)
                    android.util.Log.d("RFID_DEBUG", "✅ Banque configurée: $memoryBank → $fieldName")
                } catch (e: Throwable) {
                    android.util.Log.e("RFID_DEBUG", "configureMemoryBank erreur: ${e.message}")
                }
                mainHandler.post { result.success("Banque configurée: $memoryBank") }
            } catch (e: Throwable) {
                android.util.Log.e("RFID_DEBUG", "configureMemoryBank erreur: ${e.message}")
                mainHandler.post { result.success("Banque par défaut") }
            }
        }.start()
    }

    // ════════════════════════════════════════
    // Ajout 4 : eventReadNotify avec tid + memoryBankData
    // ════════════════════════════════════════
    override fun eventReadNotify(e: RfidReadEvents?) {
        val tags: Array<TagData>? = rfidReader?.Actions?.getReadTags(100)
        tags?.forEach { tag ->
            val tagId = tag.tagID ?: return@forEach
            android.util.Log.d("RFID_DEBUG", "🏷️ Tag lu: $tagId rssi=${tag.peakRSSI}")

            // ── Mode exercice 2 — INCHANGÉ ──
            if (singleReadResult != null && !singleReadDone) {
                singleReadDone    = true
                val pendingResult = singleReadResult!!
                singleReadResult  = null
                try { rfidReader!!.Actions.Inventory.stop() } catch (_: Throwable) {}
                mainHandler.post { pendingResult.success(tagId) }
                return
            }

            // ── Mode exercice 3 ──
            if (inventoryRunning) {
                val tidData = try {
                    val f = tag.javaClass.getDeclaredField("tid")
                    f.isAccessible = true
                    (f.get(tag) as? String) ?: ""
                } catch (_: Throwable) { "" }

                val memoryBankData = try {
                    val f = tag.javaClass.getDeclaredField("memoryBankData")
                    f.isAccessible = true
                    (f.get(tag) as? String) ?: ""
                } catch (_: Throwable) { "" }

                mainHandler.post {
                    eventSink?.success(mapOf(
                        "event"          to "tag",
                        "tagId"          to tagId,
                        "rssi"           to tag.peakRSSI.toDouble(),
                        "memoryBankData" to memoryBankData,
                        "tidData"        to tidData,
                    ))
                }
            } else {
                // ── Stream exercice 2 — INCHANGÉ ──
                mainHandler.post {
                    eventSink?.success(mapOf(
                        "event" to "tag",
                        "tagId" to tagId,
                        "rssi"  to tag.peakRSSI.toString()
                    ))
                }
            }
        }
    }

    override fun eventStatusNotify(e: RfidStatusEvents?) {
        android.util.Log.d("RFID_DEBUG", "📡 Status: ${e?.StatusEventData?.statusEventType}")
        if (e?.StatusEventData?.statusEventType == STATUS_EVENT_TYPE.DISCONNECTION_EVENT) {
            inventoryRunning = false
            mainHandler.post {
                eventSink?.success(mapOf("event" to "disconnected"))
            }
        }
    }

    override fun RFIDReaderAppeared(readerDevice: ReaderDevice?)    {}
    override fun RFIDReaderDisappeared(readerDevice: ReaderDevice?) {}

    override fun onDestroy() {
        try { rfidReader?.Events?.removeEventsListener(this) } catch (_: Throwable) {}
        try { rfidReader?.disconnect() }            catch (_: Throwable) {}
        try { Readers.deattach(this@MainActivity) } catch (_: Throwable) {}
        try { readersBluetooth?.Dispose() }         catch (_: Throwable) {}
        super.onDestroy()
    }
}