package dev.berete.dwinoai

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Handler
import android.os.Looper
import com.google.firebase.Firebase
import com.google.firebase.ai.DownloadStatus
import com.google.firebase.ai.GenerativeModel
import com.google.firebase.ai.InferenceMode
import com.google.firebase.ai.OnDeviceConfig
import com.google.firebase.ai.OnDeviceModelStatus
import com.google.firebase.ai.ai
import com.google.firebase.ai.type.GenerativeBackend
import com.google.firebase.ai.type.PublicPreviewAPI
import com.google.firebase.ai.type.content
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ConcurrentHashMap
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.TimeoutCancellationException
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeout

/**
 * The Android side of the Hybrid_Bridge (design "Hybrid bridge", task 23.2).
 *
 * It wraps the Firebase AI Logic hybrid API in `ONLY_ON_DEVICE` mode, so the SDK never falls back to the cloud: the
 * Dart router decides every fallback and bills every cloud call (design A5). The on-device model is the ML Kit
 * Prompt API through AICore, available on supported devices only. Work runs off the main thread and no prompt or
 * answer is ever logged.
 *
 * Protocol (shared with Apple and web): method channel `status`, `capabilities`, `prepare`, `generate`, `cancel`;
 * event channel `status` for progress; event channel `stream` for streamed answers. See `channel_hybrid_bridge.dart`.
 */
@OptIn(PublicPreviewAPI::class)
class HybridPlugin(messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val main = Handler(Looper.getMainLooper())
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private val jobs = ConcurrentHashMap<String, Job>()
    private var statusSink: EventChannel.EventSink? = null
    private var streamJob: Job? = null

    // The SDK needs a cloud model name to build a model. It is never used in on-device-only mode.
    private val model: GenerativeModel by lazy {
        Firebase.ai(backend = GenerativeBackend.googleAI()).generativeModel(
            modelName = UNUSED_CLOUD_MODEL,
            onDeviceConfig = OnDeviceConfig(mode = InferenceMode.ONLY_ON_DEVICE),
        )
    }

    init {
        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler(this)
        EventChannel(messenger, STATUS_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    statusSink = events
                }

                override fun onCancel(arguments: Any?) {
                    statusSink = null
                }
            },
        )
        EventChannel(messenger, STREAM_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    streamJob?.cancel()
                    streamJob = startStream(arguments as? Map<*, *>, events)
                }

                override fun onCancel(arguments: Any?) {
                    streamJob?.cancel()
                    streamJob = null
                }
            },
        )
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "status" -> scope.launch { reply(result) { currentStatus() } }
            "capabilities" -> result.success(
                mapOf(
                    "supportsImage" to true,
                    "maxInputTokens" to MAX_INPUT_TOKENS,
                    // The schema goes into the prompt: the SDK takes only compile-time schemas on device.
                    "structuredOutput" to true,
                ),
            )
            "prepare" -> scope.launch { reply(result) { prepare() } }
            "generate" -> {
                val args = call.arguments as? Map<*, *>
                val id = args?.get("id") as? String
                if (args == null || id == null) {
                    result.success(errorMap("bad_request"))
                    return
                }
                jobs[id] = scope.launch {
                    reply(result) { generate(args) }
                    jobs.remove(id)
                }
            }
            "cancel" -> {
                (call.arguments as? Map<*, *>)?.get("id")?.let { jobs.remove(it as String)?.cancel() }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    // ---- status ----

    private suspend fun currentStatus(): Map<String, Any?> {
        val extension = model.onDeviceExtension ?: return mapOf("state" to "unsupported")
        return try {
            when (extension.checkStatus()) {
                OnDeviceModelStatus.AVAILABLE -> mapOf("state" to "ready")
                OnDeviceModelStatus.DOWNLOADABLE -> mapOf("state" to "downloadable")
                OnDeviceModelStatus.DOWNLOADING -> mapOf("state" to "downloading")
                else -> mapOf("state" to "unsupported")
            }
        } catch (e: Exception) {
            mapOf("state" to "unsupported")
        }
    }

    private suspend fun prepare(): Map<String, Any?> {
        val extension = model.onDeviceExtension ?: return mapOf("state" to "unsupported")
        val current = currentStatus()
        if (current["state"] == "ready" || current["state"] == "unsupported") return current
        var total = 0L
        var last: Map<String, Any?> = mapOf("state" to "downloading")
        try {
            extension.download().collect { status ->
                when (status) {
                    is DownloadStatus.DownloadStarted -> {
                        total = status.bytesToDownload
                        emitStatus(mapOf("state" to "downloading", "progress" to 0.0))
                    }
                    is DownloadStatus.DownloadInProgress -> {
                        val progress = if (total > 0) (status.totalBytesDownloaded.toDouble() / total).coerceIn(0.0, 1.0) else null
                        emitStatus(mapOf("state" to "downloading", "progress" to progress))
                    }
                    is DownloadStatus.DownloadCompleted -> last = mapOf("state" to "ready")
                    is DownloadStatus.DownloadFailed ->
                        last = mapOf("state" to "failed", "code" to "download_failed", "retryable" to true)
                    else -> Unit
                }
            }
            if (last["state"] == "ready") runCatching { extension.warmUp() }
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            last = mapOf("state" to "failed", "code" to "download_failed", "retryable" to true)
        }
        return last
    }

    private fun emitStatus(map: Map<String, Any?>) {
        main.post { statusSink?.success(map) }
    }

    // ---- generation ----

    private fun promptOf(args: Map<*, *>): String {
        val prompt = args["prompt"] as? String ?: ""
        val schema = args["jsonSchema"] as? String ?: return prompt
        return "$prompt\n\nReply with only a JSON object that matches this JSON schema, with no other text:\n$schema"
    }

    private fun contentOf(args: Map<*, *>) = content {
        val bytes = args["imageBytes"] as? ByteArray
        if (bytes != null) {
            val bitmap: Bitmap? = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
            if (bitmap != null) image(bitmap)
        }
        text(promptOf(args))
    }

    private suspend fun generate(args: Map<*, *>): Map<String, Any?> =
        withTimeout((args["timeoutMs"] as? Int ?: DEFAULT_TIMEOUT_MS).toLong()) {
            val response = model.generateContent(contentOf(args))
            mapOf("text" to (response.text ?: ""))
        }

    private fun startStream(args: Map<*, *>?, events: EventChannel.EventSink): Job? {
        if (args == null) {
            main.post { events.success(errorMap("bad_request")); events.endOfStream() }
            return null
        }
        val id = args["id"] as? String
        val job = scope.launch {
            try {
                withTimeout((args["timeoutMs"] as? Int ?: DEFAULT_TIMEOUT_MS).toLong()) {
                    val text = StringBuilder()
                    model.generateContentStream(contentOf(args)).collect { chunk ->
                        text.append(chunk.text ?: "")
                        val soFar = text.toString()
                        main.post { events.success(mapOf("text" to soFar)) }
                    }
                }
                main.post { events.success(mapOf("done" to true)); events.endOfStream() }
            } catch (e: CancellationException) {
                if (e is TimeoutCancellationException) {
                    main.post { events.success(errorMap("timeout")); events.endOfStream() }
                }
            } catch (e: Exception) {
                main.post { events.success(errorMap("model_error", retryable = true)); events.endOfStream() }
            }
        }
        if (id != null) jobs[id] = job
        return job
    }

    /** Runs [block] and sends its map, or an error map that holds only a code. */
    private suspend fun reply(result: MethodChannel.Result, block: suspend () -> Map<String, Any?>) {
        val answer: Map<String, Any?> = try {
            block()
        } catch (e: TimeoutCancellationException) {
            errorMap("timeout")
        } catch (e: CancellationException) {
            return // Dart already stopped waiting
        } catch (e: Exception) {
            errorMap("model_error", retryable = true)
        }
        main.post { result.success(answer) }
    }

    private fun errorMap(code: String, retryable: Boolean = false): Map<String, Any?> =
        mapOf("error" to code, "retryable" to retryable)

    fun dispose() {
        scope.cancel()
    }

    private companion object {
        const val METHOD_CHANNEL = "dev.berete.dwinoai/hybrid"
        const val STATUS_CHANNEL = "dev.berete.dwinoai/hybrid/status"
        const val STREAM_CHANNEL = "dev.berete.dwinoai/hybrid/stream"
        const val UNUSED_CLOUD_MODEL = "unused-in-on-device-only-mode"

        // Verify on a device: the ML Kit Prompt API limit (design Open Item 2).
        const val MAX_INPUT_TOKENS = 4000
        const val DEFAULT_TIMEOUT_MS = 30000
    }
}
