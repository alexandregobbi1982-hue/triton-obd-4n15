package br.com.tritonobd.triton_obd

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.media.ToneGenerator
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.util.UUID
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "br.com.tritonobd/elm327"
        private const val REQ_BT_PERMISSIONS = 4201
        private val SPP_UUID: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val ioExecutor = Executors.newSingleThreadExecutor()

    private var btSocket: BluetoothSocket? = null
    private var inputStream: InputStream? = null
    private var outputStream: OutputStream? = null
    private var pendingPermResult: MethodChannel.Result? = null
    private var toneGenerator: ToneGenerator? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasPermissions" -> result.success(hasBtPermissions())
                    "requestPermissions" -> requestBtPermissions(result)
                    "isBluetoothEnabled" -> {
                        val adapter = getBtAdapter()
                        result.success(adapter?.isEnabled == true)
                    }
                    "getPairedDevices" -> getPairedDevices(result)
                    "connect" -> {
                        val address = call.argument<String>("address")
                        if (address.isNullOrBlank()) {
                            result.error("INVALID_ADDR", "Endereço Bluetooth vazio", null)
                        } else {
                            connectToDevice(address, result)
                        }
                    }
                    "sendCommand" -> {
                        val cmd = call.argument<String>("command") ?: ""
                        val timeoutMs = call.argument<Int>("timeoutMs") ?: 2500
                        val terminator = call.argument<String>("terminator") ?: ">"
                        sendCommand(cmd, timeoutMs, terminator, result)
                    }
                    "disconnect" -> {
                        ioExecutor.execute {
                            closeSocket()
                            mainHandler.post { result.success(true) }
                        }
                    }
                    "isConnected" -> result.success(btSocket?.isConnected == true)
                    "playAlertTone" -> {
                        val severity = call.argument<String>("severity") ?: "warning"
                        playAlertTone(severity)
                        result.success(true)
                    }
                    "setKeepScreenOn" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        mainHandler.post {
                            if (enabled) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            }
                        }
                        result.success(true)
                    }
                    "saveCsv" -> {
                        val fileName = call.argument<String>("fileName") ?: "triton_log.csv"
                        val content = call.argument<String>("content") ?: ""
                        val share = call.argument<Boolean>("share") ?: false
                        saveCsv(fileName, content, share, result)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun getBtAdapter(): BluetoothAdapter? {
        val manager = getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        return manager?.adapter ?: @Suppress("DEPRECATION") BluetoothAdapter.getDefaultAdapter()
    }

    private fun requiredPermissions(): Array<String> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(
                Manifest.permission.BLUETOOTH_CONNECT,
                Manifest.permission.BLUETOOTH_SCAN,
            )
        } else {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }
    }

    private fun hasBtPermissions(): Boolean {
        return requiredPermissions().all {
            ContextCompat.checkSelfPermission(this, it) == PackageManager.PERMISSION_GRANTED
        }
    }

    private fun requestBtPermissions(result: MethodChannel.Result) {
        if (hasBtPermissions()) {
            result.success(true)
            return
        }
        pendingPermResult = result
        ActivityCompat.requestPermissions(this, requiredPermissions(), REQ_BT_PERMISSIONS)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_BT_PERMISSIONS) {
            val granted = grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED }
            pendingPermResult?.success(granted)
            pendingPermResult = null
        }
    }

    @SuppressLint("MissingPermission")
    private fun getPairedDevices(result: MethodChannel.Result) {
        if (!hasBtPermissions()) {
            result.error("NO_PERMISSION", "Permissão Bluetooth não concedida", null)
            return
        }
        val adapter = getBtAdapter()
        if (adapter == null || !adapter.isEnabled) {
            result.error("BT_DISABLED", "Bluetooth está desativado", null)
            return
        }
        try {
            val list = adapter.bondedDevices.orEmpty().map { device ->
                val name = device.name ?: "Dispositivo sem nome"
                val upper = name.uppercase()
                val isElm = upper.contains("OBD") ||
                    upper.contains("ELM") ||
                    upper.contains("VLINK") ||
                    upper.contains("VEEPEAK") ||
                    upper.contains("KONNWEI") ||
                    upper.contains("CARISTA") ||
                    upper.contains("VGATE") ||
                    upper.contains("SCAN") ||
                    upper.contains("CDP") ||
                    upper.contains("DS150") ||
                    upper.contains("AUTOCOM") ||
                    upper.contains("DELPHI") ||
                    upper.contains("VCI")
                mapOf(
                    "name" to name,
                    "address" to device.address,
                    "isElmLike" to isElm,
                )
            }.sortedByDescending { (it["isElmLike"] as? Boolean) == true }
            result.success(list)
        } catch (e: SecurityException) {
            result.error("SECURITY_ERROR", e.message, null)
        }
    }

    @SuppressLint("MissingPermission")
    private fun connectToDevice(address: String, result: MethodChannel.Result) {
        if (!hasBtPermissions()) {
            result.error("NO_PERMISSION", "Permissão Bluetooth não concedida", null)
            return
        }
        ioExecutor.execute {
            try {
                closeSocket()
                val adapter = getBtAdapter()
                    ?: throw IOException("Adaptador Bluetooth indisponível")
                if (!adapter.isEnabled) {
                    throw IOException("Bluetooth está desativado")
                }
                val device: BluetoothDevice = adapter.getRemoteDevice(address)
                try {
                    adapter.cancelDiscovery()
                } catch (_: Exception) {
                }

                var socket: BluetoothSocket? = null
                try {
                    socket = device.createRfcommSocketToServiceRecord(SPP_UUID)
                    socket.connect()
                } catch (_: IOException) {
                    try {
                        socket?.close()
                    } catch (_: Exception) {
                    }
                    // Fallback para clones ELM327 (canal 1) e DS150E/CDP+ (canal 3)
                    var connected = false
                    for (channel in intArrayOf(1, 3)) {
                        try {
                            val fallbackMethod = device.javaClass.getMethod("createRfcommSocket", Int::class.javaPrimitiveType)
                            val candidate = fallbackMethod.invoke(device, channel) as BluetoothSocket
                            candidate.connect()
                            socket = candidate
                            connected = true
                            break
                        } catch (_: Exception) {
                        }
                    }
                    if (!connected) {
                        throw IOException("Não foi possível abrir socket SPP/RFCOMM (UUID/ch1/ch3)")
                    }
                }

                btSocket = socket
                inputStream = socket?.inputStream
                outputStream = socket?.outputStream
                mainHandler.post { result.success(true) }
            } catch (e: Exception) {
                closeSocket()
                mainHandler.post {
                    result.error("CONNECT_FAILED", e.message ?: "Falha ao conectar no adaptador", null)
                }
            }
        }
    }

    private fun sendCommand(
        cmd: String,
        timeoutMs: Int,
        terminator: String,
        result: MethodChannel.Result,
    ) {
        ioExecutor.execute {
            val out = outputStream
            val inp = inputStream
            if (btSocket?.isConnected != true || out == null || inp == null) {
                mainHandler.post { result.error("NOT_CONNECTED", "Adaptador não conectado", null) }
                return@execute
            }
            try {
                // Drena bytes pendentes antigos no buffer antes de enviar novo comando
                while (inp.available() > 0) {
                    inp.read()
                }
                val payload = (cmd.trim() + "\r").toByteArray(Charsets.US_ASCII)
                out.write(payload)
                out.flush()

                val sb = StringBuilder()
                val buf = ByteArray(256)
                val deadline = System.currentTimeMillis() + timeoutMs.coerceIn(300, 10000)

                while (System.currentTimeMillis() < deadline) {
                    val available = inp.available()
                    if (available > 0) {
                        val read = inp.read(buf, 0, minOf(available, buf.size))
                        if (read > 0) {
                            val chunk = String(buf, 0, read, Charsets.US_ASCII)
                            sb.append(chunk)
                            if (terminator.isNotEmpty() && sb.contains(terminator)) {
                                break
                            }
                        }
                    } else {
                        Thread.sleep(15)
                    }
                }
                val response = sb.toString()
                mainHandler.post { result.success(response) }
            } catch (e: Exception) {
                closeSocket()
                mainHandler.post { result.error("IO_ERROR", e.message ?: "Erro de comunicação SPP", null) }
            }
        }
    }

    private fun closeSocket() {
        try {
            inputStream?.close()
        } catch (_: Exception) {
        }
        try {
            outputStream?.close()
        } catch (_: Exception) {
        }
        try {
            btSocket?.close()
        } catch (_: Exception) {
        }
        inputStream = null
        outputStream = null
        btSocket = null
    }

    private fun playAlertTone(severity: String) {
        ioExecutor.execute {
            try {
                if (toneGenerator == null) {
                    toneGenerator = ToneGenerator(AudioManager.STREAM_ALARM, 90)
                }
                val tg = toneGenerator ?: return@execute
                if (severity == "critical") {
                    tg.startTone(ToneGenerator.TONE_CDMA_EMERGENCY_RINGBACK, 280)
                    Thread.sleep(320)
                    tg.startTone(ToneGenerator.TONE_CDMA_EMERGENCY_RINGBACK, 280)
                } else {
                    tg.startTone(ToneGenerator.TONE_PROP_BEEP2, 220)
                }
            } catch (_: Exception) {
            }
        }
    }

    private fun saveCsv(fileName: String, content: String, share: Boolean, result: MethodChannel.Result) {
        ioExecutor.execute {
            try {
                val safeName = fileName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
                val dir = getExternalFilesDir(Environment.DIRECTORY_DOCUMENTS) ?: filesDir
                if (!dir.exists()) dir.mkdirs()
                val file = File(dir, safeName)
                file.writeText(content, Charsets.UTF_8)

                mainHandler.post {
                    if (share) {
                        val intent = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_SUBJECT, "Log TritonOBD 4N15 - $safeName")
                            putExtra(Intent.EXTRA_TEXT, content)
                        }
                        startActivity(Intent.createChooser(intent, "Compartilhar log CSV"))
                    }
                    result.success(file.absolutePath)
                }
            } catch (e: Exception) {
                mainHandler.post { result.error("SAVE_ERROR", e.message ?: "Erro ao salvar CSV", null) }
            }
        }
    }

    override fun onDestroy() {
        closeSocket()
        toneGenerator?.release()
        toneGenerator = null
        ioExecutor.shutdownNow()
        super.onDestroy()
    }
}
