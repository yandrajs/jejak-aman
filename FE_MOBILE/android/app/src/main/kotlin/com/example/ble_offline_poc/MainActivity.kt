package com.example.ble_offline_poc

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothGattServer
import android.bluetooth.BluetoothGattServerCallback
import android.bluetooth.BluetoothGattService
import android.bluetooth.BluetoothManager
import android.bluetooth.le.AdvertiseCallback
import android.bluetooth.le.AdvertiseData
import android.bluetooth.le.AdvertiseSettings
import android.bluetooth.le.BluetoothLeAdvertiser
import android.content.Context
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import android.os.Bundle
import android.os.BatteryManager
import android.os.ParcelUuid
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.nio.charset.StandardCharsets
import java.util.UUID

class MainActivity : FlutterActivity() {

    companion object {

        private const val METHOD_CHANNEL =
            "ble_poc/native"

        private const val EVENT_CHANNEL =
            "ble_poc/events"

        private val SERVICE_UUID: UUID =
            UUID.fromString(
                "0000A001-0000-1000-8000-00805F9B34FB"
            )

        private val RX_UUID: UUID =
            UUID.fromString(
                "0000A002-0000-1000-8000-00805F9B34FB"
            )

        private val TX_UUID: UUID =
            UUID.fromString(
                "0000A003-0000-1000-8000-00805F9B34FB"
            )

        private val CCCD_UUID: UUID =
            UUID.fromString(
                "00002902-0000-1000-8000-00805F9B34FB"
            )
    }

    private var eventSink:
            EventChannel.EventSink? = null

    private lateinit var bluetoothManager:
            BluetoothManager

    private var bluetoothAdapter:
            BluetoothAdapter? = null

    private var gattServer:
            BluetoothGattServer? = null

    private var advertiser:
            BluetoothLeAdvertiser? = null

    private var txCharacteristic:
            BluetoothGattCharacteristic? = null

    private val connectedDevices =
        mutableSetOf<BluetoothDevice>()

    override fun onCreate(
        savedInstanceState: Bundle?
    ) {
        super.onCreate(
            savedInstanceState
        )

        bluetoothManager =
            getSystemService(
                Context.BLUETOOTH_SERVICE
            ) as BluetoothManager

        bluetoothAdapter =
            bluetoothManager.adapter
    }

    override fun configureFlutterEngine(
        flutterEngine: FlutterEngine
    ) {
        super.configureFlutterEngine(
            flutterEngine
        )

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            METHOD_CHANNEL
        ).setMethodCallHandler {
                call,
                result ->

            when (call.method) {

                "getBatteryLevel" -> {
                    val manager = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
                    result.success(manager.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY))
                }

                "startHost" -> {

                    startBleServer(call.argument<String>("deviceId"))

                    result.success(
                        true
                    )
                }

                "stopHost" -> {

                    stopBleServer()

                    result.success(
                        true
                    )
                }

                "broadcastMessage" -> {
                    val message = call.argument<String>("message")
                    if (message.isNullOrBlank()) {
                        result.error("INVALID", "Message kosong", null)
                    } else {
                        sendNotification(message)
                        result.success(true)
                    }
                }

                "sendNotification" -> {
                    val title = call.argument<String>("title") ?: "JejakAman"
                    val body = call.argument<String>("body") ?: ""
                    sendAndroidNotification(title, body)
                    result.success(true)
                }


                "startForegroundService" -> {
                    try {
                        val serviceIntent = BleGroupForegroundService.startIntent(this)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            startForegroundService(serviceIntent)
                        } else {
                            startService(serviceIntent)
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("FG_SERVICE_ERROR", e.message, null)
                    }
                }

                "stopForegroundService" -> {
                    try {
                        val serviceIntent = BleGroupForegroundService.stopIntent(this)
                        startService(serviceIntent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("FG_SERVICE_ERROR", e.message, null)
                    }
                }

                "checkMultipleAdvertisement" -> {
                    val supported = bluetoothAdapter?.isMultipleAdvertisementSupported ?: false
                    result.success(supported)
                }

                else -> {
                    result.notImplemented()
                }
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            EVENT_CHANNEL
        ).setStreamHandler(
            object :
                EventChannel.StreamHandler {

                override fun onListen(
                    arguments: Any?,
                    events: EventChannel.EventSink?
                ) {
                    eventSink =
                        events
                }

                override fun onCancel(
                    arguments: Any?
                ) {
                    eventSink =
                        null
                }
            }
        )
    }

    // ============================================================
    // START BLE SERVER
    // ============================================================

    private fun startBleServer(deviceId: String?) {

        val adapter =
            bluetoothAdapter

        if (adapter == null) {
            sendError(
                "Bluetooth adapter tidak tersedia"
            )
            return
        }

        if (!adapter.isEnabled) {
            sendError(
                "Bluetooth belum ON"
            )
            return
        }

        if (Build.VERSION.SDK_INT >=
            Build.VERSION_CODES.S
        ) {

            if (
                checkSelfPermission(
                    Manifest.permission.BLUETOOTH_ADVERTISE
                ) !=
                android.content.pm.PackageManager.PERMISSION_GRANTED
            ) {
                sendError(
                    "BLUETOOTH_ADVERTISE permission denied"
                )
                return
            }

            if (
                checkSelfPermission(
                    Manifest.permission.BLUETOOTH_CONNECT
                ) !=
                android.content.pm.PackageManager.PERMISSION_GRANTED
            ) {
                sendError(
                    "BLUETOOTH_CONNECT permission denied"
                )
                return
            }
        }

        try {

            stopBleServer()

            // ----------------------------------------------------
            // GATT SERVER
            // ----------------------------------------------------

            gattServer =
                bluetoothManager.openGattServer(
                    this,
                    gattCallback
                )

            // ----------------------------------------------------
            // RX CHARACTERISTIC
            // ----------------------------------------------------

            val rx =
                BluetoothGattCharacteristic(
                    RX_UUID,
                    BluetoothGattCharacteristic.PROPERTY_WRITE or
                            BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE,
                    BluetoothGattCharacteristic.PERMISSION_WRITE
                )

            // ----------------------------------------------------
            // TX CHARACTERISTIC
            // ----------------------------------------------------

            txCharacteristic =
                BluetoothGattCharacteristic(
                    TX_UUID,
                    BluetoothGattCharacteristic.PROPERTY_NOTIFY or
                            BluetoothGattCharacteristic.PROPERTY_READ,
                    BluetoothGattCharacteristic.PERMISSION_READ
                )

            // ----------------------------------------------------
            // CCCD
            // ----------------------------------------------------

            val descriptor =
                BluetoothGattDescriptor(
                    CCCD_UUID,
                    BluetoothGattDescriptor.PERMISSION_READ or
                            BluetoothGattDescriptor.PERMISSION_WRITE
                )

            txCharacteristic?.addDescriptor(
                descriptor
            )

            // ----------------------------------------------------
            // SERVICE
            // ----------------------------------------------------

            val service =
                BluetoothGattService(
                    SERVICE_UUID,
                    BluetoothGattService.SERVICE_TYPE_PRIMARY
                )

            service.addCharacteristic(
                rx
            )

            service.addCharacteristic(
                txCharacteristic
            )

            // ----------------------------------------------------
            // REGISTER SERVICE
            // ----------------------------------------------------

            gattServer?.addService(
                service
            )

            sendLog(
                "GATT Server started"
            )

            // ----------------------------------------------------
            // ADVERTISING
            // ----------------------------------------------------

            advertiser =
                adapter.bluetoothLeAdvertiser

            if (advertiser == null) {

                sendError(
                    "BLE advertiser tidak tersedia"
                )

                return
            }

            val settings =
                AdvertiseSettings.Builder()
                    .setAdvertiseMode(
                        AdvertiseSettings.ADVERTISE_MODE_LOW_LATENCY
                    )
                    .setTxPowerLevel(
                        AdvertiseSettings.ADVERTISE_TX_POWER_HIGH
                    )
                    .setConnectable(
                        true
                    )
                    .build()

            val advertiseData =
                AdvertiseData.Builder()
                    .setIncludeDeviceName(
                        false
                    )
                    .addServiceUuid(
                        ParcelUuid(
                            SERVICE_UUID
                        )
                    )
                    .addServiceData(
                        ParcelUuid(SERVICE_UUID),
                        (deviceId ?: "unknown").toByteArray(StandardCharsets.UTF_8)
                    )
                    .build()

            val scanResponse =
                AdvertiseData.Builder()
                    .setIncludeTxPowerLevel(
                        true
                    )
                    .build()

            advertiser?.startAdvertising(
                settings,
                advertiseData,
                scanResponse,
                advertiseCallback
            )

        } catch (e: Exception) {

            sendError(
                "Start BLE server error: ${e.message}"
            )
        }
    }

    // ============================================================
    // ADVERTISE CALLBACK
    // ============================================================

    private val advertiseCallback =
        object : AdvertiseCallback() {

            override fun onStartSuccess(
                settingsInEffect:
                    AdvertiseSettings?
            ) {
                sendStatus(
                    "HOST ACTIVE"
                )

                sendLog(
                    "BLE advertising started"
                )
            }

            override fun onStartFailure(
                errorCode: Int
            ) {
                sendError(
                    "Advertising failed: $errorCode"
                )
            }
        }

    // ============================================================
    // GATT CALLBACK
    // ============================================================

    private val gattCallback =
        object : BluetoothGattServerCallback() {

            override fun onConnectionStateChange(
                device: BluetoothDevice?,
                status: Int,
                newState: Int
            ) {
                super.onConnectionStateChange(
                    device,
                    status,
                    newState
                )

                if (device == null) {
                    return
                }

                when (newState) {

                    android.bluetooth.BluetoothProfile.STATE_CONNECTED -> {

                        connectedDevices.add(
                            device
                        )

                        sendLog(
                            "Client connected: ${device.address}"
                        )

                        sendStatus(
                            "CLIENT CONNECTED"
                        )
                    }

                    android.bluetooth.BluetoothProfile.STATE_DISCONNECTED -> {

                        connectedDevices.remove(
                            device
                        )

                        sendLog(
                            "Client disconnected: ${device.address}"
                        )

                        if (
                            connectedDevices.isEmpty()
                        ) {
                            sendStatus(
                                "HOST ACTIVE"
                            )
                        }
                    }
                }
            }

            override fun onServiceAdded(
                status: Int,
                service: BluetoothGattService?
            ) {
                super.onServiceAdded(
                    status,
                    service
                )

                if (status ==
                    android.bluetooth.BluetoothGatt.GATT_SUCCESS
                ) {
                    sendLog(
                        "Service registered successfully"
                    )
                } else {
                    sendError(
                        "Service registration failed: $status"
                    )
                }
            }

            override fun onDescriptorWriteRequest(
                device: BluetoothDevice?,
                requestId: Int,
                descriptor: BluetoothGattDescriptor?,
                preparedWrite: Boolean,
                responseNeeded: Boolean,
                offset: Int,
                value: ByteArray?
            ) {
                super.onDescriptorWriteRequest(
                    device,
                    requestId,
                    descriptor,
                    preparedWrite,
                    responseNeeded,
                    offset,
                    value
                )

                if (descriptor == null) {
                    return
                }

                if (
                    descriptor.uuid ==
                    CCCD_UUID
                ) {

                    if (responseNeeded) {

                        gattServer?.sendResponse(
                            device,
                            requestId,
                            android.bluetooth.BluetoothGatt.GATT_SUCCESS,
                            0,
                            value
                        )
                    }

                    sendLog(
                        "Client enabled notification"
                    )
                }
            }

            override fun onCharacteristicWriteRequest(
                device: BluetoothDevice?,
                requestId: Int,
                characteristic:
                    BluetoothGattCharacteristic?,
                preparedWrite: Boolean,
                responseNeeded: Boolean,
                offset: Int,
                value: ByteArray?
            ) {
                super.onCharacteristicWriteRequest(
                    device,
                    requestId,
                    characteristic,
                    preparedWrite,
                    responseNeeded,
                    offset,
                    value
                )

                if (
                    device == null ||
                    characteristic == null ||
                    value == null
                ) {
                    return
                }

                if (
                    characteristic.uuid ==
                    RX_UUID
                ) {

                    val message =
                        String(
                            value,
                            StandardCharsets.UTF_8
                        )

                    sendLog(
                        "RX: $message"
                    )

                    sendReceived(
                        message
                    )

                    if (responseNeeded) {

                        gattServer?.sendResponse(
                            device,
                            requestId,
                            android.bluetooth.BluetoothGatt.GATT_SUCCESS,
                            0,
                            null
                        )
                    }
                }
            }
        }

    // ============================================================
    // SEND NOTIFICATION
    // ============================================================

    private fun sendNotification(
        message: String
    ) {

        val characteristic =
            txCharacteristic
                ?: return

        val value =
            message.toByteArray(
                StandardCharsets.UTF_8
            )

        characteristic.value =
            value

        for (device in connectedDevices) {

            try {

                if (
                    Build.VERSION.SDK_INT >=
                    Build.VERSION_CODES.TIRAMISU
                ) {

                    gattServer?.notifyCharacteristicChanged(
                        device,
                        characteristic,
                        false,
                        value
                    )

                } else {

                    @Suppress(
                        "DEPRECATION"
                    )

                    gattServer?.notifyCharacteristicChanged(
                        device,
                        characteristic,
                        false
                    )
                }

            } catch (e: Exception) {

                sendError(
                    "Notification error: ${e.message}"
                )
            }
        }

        sendLog(
            "TX: $message"
        )
    }

    private fun sendAndroidNotification(title: String, body: String) {
        val channelId = "jejakaman_safety"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                channelId,
                "JejakAman Safety",
                NotificationManager.IMPORTANCE_HIGH
            )
            val manager = getSystemService(NotificationManager::class.java)
            manager?.createNotificationChannel(channel)
        }

        val notification = NotificationCompat.Builder(this, channelId)
            .setSmallIcon(android.R.drawable.ic_dialog_alert)
            .setContentTitle(title)
            .setContentText(body)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .build()

        NotificationManagerCompat.from(this).notify(
            (System.currentTimeMillis() % Int.MAX_VALUE).toInt(),
            notification
        )
    }

    // ============================================================
    // STOP SERVER
    // ============================================================

    private fun stopBleServer() {

        try {

            advertiser?.stopAdvertising(
                advertiseCallback
            )

        } catch (_: Exception) {
        }

        advertiser =
            null

        try {

            gattServer?.close()

        } catch (_: Exception) {
        }

        gattServer =
            null

        connectedDevices.clear()

        txCharacteristic =
            null

        sendLog(
            "BLE server stopped"
        )
    }

    // ============================================================
    // EVENT HELPERS
    // ============================================================

    private fun sendStatus(
        status: String
    ) {
        runOnUiThread {

            eventSink?.success(
                mapOf(
                    "type" to "status",
                    "value" to status
                )
            )
        }
    }

    private fun sendReceived(
        message: String
    ) {
        runOnUiThread {

            eventSink?.success(
                mapOf(
                    "type" to "received",
                    "value" to message
                )
            )
        }
    }

    private fun sendLog(
        message: String
    ) {
        runOnUiThread {

            eventSink?.success(
                mapOf(
                    "type" to "log",
                    "value" to message
                )
            )
        }
    }

    private fun sendError(
        message: String
    ) {
        runOnUiThread {

            eventSink?.success(
                mapOf(
                    "type" to "error",
                    "value" to message
                )
            )
        }
    }

    override fun onDestroy() {

        stopBleServer()

        super.onDestroy()
    }
}
