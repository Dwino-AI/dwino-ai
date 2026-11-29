package dev.berete.dwinoai

import android.graphics.BitmapFactory
import android.os.Handler
import android.os.Looper
import com.google.firebase.Firebase
import com.google.firebase.ai.DownloadStatus
import com.google.firebase.ai.GenerativeModel
import com.google.firebase.ai.InferenceMode
import com.google.firebase.ai.InferenceSource
import com.google.firebase.ai.OnDeviceConfig
import com.google.firebase.ai.OnDeviceModelStatus
import com.google.firebase.ai.ai
import com.google.firebase.ai.type.ContentModality
import com.google.firebase.ai.type.GenerateContentResponse
import com.google.firebase.ai.type.GenerativeBackend
import com.google.firebase.ai.type.ModalityTokenCount
import com.google.firebase.ai.type.PublicPreviewAPI
import com.google.firebase.ai.type.UsageMetadata
import com.google.firebase.ai.type.content
import com.google.firebase.ai.type.generationConfig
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
 * The Android side of the Hybrid_Bridge (design "Hybrid bridge", A5). It only exposes the Firebase AI Logic hybrid
 * calls and passes the SDK values back as plain maps: the mode, the cloud model, the prompt and every decision come
 * from Dart (`channel_hybrid_bridge.dart` documents the protocol). Work runs off the main thread and no prompt or
 * answer is logged.
 */
@OptIn(PublicPreviewAPI::class)
class HybridPlugin(messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val main = Handler(Looper.getMainLooper())
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    private val jobs = ConcurrentHashMap<String, Job>()
    private var downloadJob: Job? = null
    private var streamJob: Job? = null

    init {
        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler(this)
        EventChannel(messenger, DOWNLOAD_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    downloadJob?.cancel()
                    val args = arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                    downloadJob = scope.launch { download(args, events) }
                }

                override fun onCancel(arguments: Any?) {
                    downloadJob?.cancel()
                    downloadJob = null
                }
            },
        )
        EventChannel(messenger, STREAM_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    streamJob?.cancel()
                    streamJob = stream(arguments as? Map<*, *> ?: emptyMap<Any, Any>(), events)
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
            "checkStatus" -> {
                val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                scope.launch { reply(result) { mapOf("status" to statusName(args)) } }
            }
            "warmUp" -> {
                val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                scope.launch {
                    reply(result) {
                        statusModel(args).onDeviceExtension?.warmUp()
                        emptyMap()
                    }
                }
            }
            "generate" -> {
                val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                val id = args["id"] as? String ?: ""
                jobs[id] = scope.launch {
                    reply(result) { withTimeout(timeoutOf(args)) { responseMap(model(args).generateContent(contentOf(args))) } }
                    jobs.remove(id)
                }
            }
            "cancel" -> {
                (call.arguments as? Map<*, *>)?.get("id")?.let { jobs.remove(it)?.cancel() }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    // ---- SDK objects ----

    /** The backend Dart chose: Agent Platform (with its location) or the Gemini Developer API. */
    private fun ai(args: Map<*, *>) = Firebase.ai(
        backend = if (args["backend"] == "agent_platform") {
            GenerativeBackend.agentPlatform(args["location"] as? String ?: "global")
        } else {
            GenerativeBackend.googleAI()
        },
        useLimitedUseAppCheckTokens = true,
    )

    private fun modeOf(wire: Any?): InferenceMode = when (wire) {
        "prefer_on_device" -> InferenceMode.PREFER_ON_DEVICE
        "only_in_cloud" -> InferenceMode.ONLY_IN_CLOUD
        else -> InferenceMode.ONLY_ON_DEVICE
    }

    /** The model of one request, with the mode and the cloud model Dart chose. */
    private fun model(args: Map<*, *>): GenerativeModel {
        val maxTokens = args["maxOutputTokens"] as? Int
        return ai(args).generativeModel(
            modelName = args["cloudModel"] as? String ?: NO_CLOUD_MODEL,
            generationConfig = maxTokens?.let { generationConfig { maxOutputTokens = it } },
            onDeviceConfig = OnDeviceConfig(mode = modeOf(args["mode"]), maxOutputTokens = maxTokens),
        )
    }

    /** A model for the status, download and warm-up calls, which never reach the cloud. */
    private fun statusModel(args: Map<*, *>): GenerativeModel = ai(args).generativeModel(
        modelName = NO_CLOUD_MODEL,
        onDeviceConfig = OnDeviceConfig(mode = InferenceMode.ONLY_ON_DEVICE),
    )

    private suspend fun statusName(args: Map<*, *>): String {
        val extension = statusModel(args).onDeviceExtension ?: return "UNAVAILABLE"
        return when (extension.checkStatus()) {
            OnDeviceModelStatus.AVAILABLE -> "AVAILABLE"
            OnDeviceModelStatus.DOWNLOADABLE -> "DOWNLOADABLE"
            OnDeviceModelStatus.DOWNLOADING -> "DOWNLOADING"
            else -> "UNAVAILABLE"
        }
    }

    private fun contentOf(args: Map<*, *>) = content {
        (args["imageBytes"] as? ByteArray)?.let { bytes ->
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size)?.let { image(it) }
        }
        text(args["prompt"] as? String ?: "")
    }

    private fun timeoutOf(args: Map<*, *>): Long = (args["timeoutMs"] as? Int ?: DEFAULT_TIMEOUT_MS).toLong()

    // ---- results as plain maps ----

    private fun responseMap(r: GenerateContentResponse): Map<String, Any?> = mapOf(
        "text" to (r.text ?: ""),
        "inferenceSource" to sourceName(r.inferenceSource),
        "usage" to r.usageMetadata?.let { usageMap(it) },
    )

    private fun sourceName(s: InferenceSource): String = if (s == InferenceSource.ON_DEVICE) "ON_DEVICE" else "IN_CLOUD"

    private fun usageMap(u: UsageMetadata): Map<String, Any?> = mapOf(
        "promptTokenCount" to u.promptTokenCount,
        "candidatesTokenCount" to u.candidatesTokenCount,
        "thoughtsTokenCount" to u.thoughtsTokenCount,
        "cachedContentTokenCount" to u.cachedContentTokenCount,
        "toolUsePromptTokenCount" to u.toolUsePromptTokenCount,
        "promptTokensDetails" to u.promptTokensDetails.map(::detailMap),
        "candidatesTokensDetails" to u.candidatesTokensDetails.map(::detailMap),
        "cacheTokensDetails" to u.cacheTokensDetails.map(::detailMap),
    )

    private fun detailMap(d: ModalityTokenCount): Map<String, Any?> = mapOf(
        "modality" to when (d.modality) {
            ContentModality.IMAGE -> "IMAGE"
            ContentModality.AUDIO -> "AUDIO"
            ContentModality.VIDEO -> "VIDEO"
            else -> "TEXT"
        },
        "tokenCount" to d.tokenCount,
    )

    private fun errorMap(code: String, retryable: Boolean = false): Map<String, Any?> =
        mapOf("error" to code, "retryable" to retryable)

    // ---- calls ----

    private suspend fun download(args: Map<*, *>, events: EventChannel.EventSink) {
        val extension = statusModel(args).onDeviceExtension
        if (extension == null) {
            send(events, mapOf("event" to "failed"), end = true)
            return
        }
        try {
            extension.download().collect { status ->
                val event: Map<String, Any?>? = when (status) {
                    is DownloadStatus.DownloadStarted -> mapOf("event" to "started", "bytesToDownload" to status.bytesToDownload)
                    is DownloadStatus.DownloadInProgress -> mapOf("event" to "progress", "bytesDownloaded" to status.totalBytesDownloaded)
                    is DownloadStatus.DownloadCompleted -> mapOf("event" to "completed")
                    is DownloadStatus.DownloadFailed -> mapOf("event" to "failed")
                    else -> null
                }
                if (event != null) send(events, event)
            }
            send(events, null, end = true)
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            send(events, mapOf("event" to "failed"), end = true)
        }
    }

    private fun stream(args: Map<*, *>, events: EventChannel.EventSink): Job {
        val id = args["id"] as? String ?: ""
        val job = scope.launch {
            try {
                var last: GenerateContentResponse? = null
                withTimeout(timeoutOf(args)) {
                    model(args).generateContentStream(contentOf(args)).collect { chunk ->
                        last = chunk
                        send(events, mapOf("text" to (chunk.text ?: "")))
                    }
                }
                val final = last
                send(
                    events,
                    mapOf(
                        "done" to true,
                        "inferenceSource" to (final?.let { sourceName(it.inferenceSource) } ?: "IN_CLOUD"),
                        "usage" to final?.usageMetadata?.let { usageMap(it) },
                    ),
                    end = true,
                )
            } catch (e: TimeoutCancellationException) {
                send(events, errorMap("timeout"), end = true)
            } catch (e: CancellationException) {
                // Dart stopped listening.
            } catch (e: Exception) {
                send(events, errorMap("model_error", retryable = true), end = true)
            } finally {
                jobs.remove(id)
            }
        }
        jobs[id] = job
        return job
    }

    private fun send(events: EventChannel.EventSink, event: Map<String, Any?>?, end: Boolean = false) {
        main.post {
            if (event != null) events.success(event)
            if (end) events.endOfStream()
        }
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

    fun dispose() {
        scope.cancel()
    }

    private companion object {
        const val METHOD_CHANNEL = "dev.berete.dwinoai/hybrid"
        const val DOWNLOAD_CHANNEL = "dev.berete.dwinoai/hybrid/download"
        const val STREAM_CHANNEL = "dev.berete.dwinoai/hybrid/stream"

        // The SDK needs a model name to build a model; calls in on-device-only mode never use it.
        const val NO_CLOUD_MODEL = "on-device-only"
        const val DEFAULT_TIMEOUT_MS = 30000
    }
}
