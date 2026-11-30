package com.lib.flutter_quick_video_encoder;

import android.media.Image;
import android.media.MediaCodec;
import android.media.MediaCodecInfo;
import android.media.MediaCodecList;
import android.media.MediaFormat;
import android.media.MediaMuxer;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;

import java.nio.ByteBuffer;
import java.io.PrintWriter;
import java.io.StringWriter;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.RejectedExecutionException;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.TimeoutException;
import java.util.LinkedList;
import java.util.Queue;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

class InputData {
    enum DataType { VIDEO, AUDIO, STOP }
    public DataType type;
    public byte[] data;

    public InputData(DataType type, byte[] data) {
        this.type = type;
        this.data = data;
    }
}

class EncodedData {
    public ByteBuffer byteBuffer;
    public MediaCodec.BufferInfo bufferInfo;

    public EncodedData(ByteBuffer byteBuffer, MediaCodec.BufferInfo bufferInfo) {
        this.byteBuffer = byteBuffer;
        this.bufferInfo = bufferInfo;
    }
}

public class FlutterQuickVideoEncoderPlugin implements
    FlutterPlugin,
    MethodChannel.MethodCallHandler
{
    private static final String TAG = "[FQVE-Android]";
    private static final String CHANNEL_NAME = "flutter_quick_video_encoder/methods";

    private MethodChannel mMethodChannel;
    private int mWidth;
    private int mHeight;
    private int mFps;
    private boolean mMuxerStarted;
    private MediaCodec mVideoEncoder;
    private MediaCodec mAudioEncoder;
    private MediaMuxer mMediaMuxer;
    private int mVideoFrameIdx;
    private int mAudioFrameIdx;
    private int mVideoTrackIndex;
    private int mAudioTrackIndex;
    private int mTrackCount;
    private int mAudioChannels;
    private Queue<EncodedData> videoQueue = new LinkedList<>();
    private Queue<EncodedData> audioQueue = new LinkedList<>();

    // input queue for video, audio, and stop signals
    private BlockingQueue<InputData> inputQueue = new LinkedBlockingQueue<>(5);

    // signal encoding success or error
    private volatile CompletableFuture<Void> processingResult;

    private volatile Thread processingThread;

    @Override
    public void onAttachedToEngine(FlutterPluginBinding binding) {
        BinaryMessenger messenger = binding.getBinaryMessenger();
        mMethodChannel = new MethodChannel(messenger, CHANNEL_NAME);
        mMethodChannel.setMethodCallHandler(this);
    }

    @Override
    public void onDetachedFromEngine(FlutterPluginBinding binding) {
        mMethodChannel.setMethodCallHandler(null);
        worker.shutdownNow();
    }

    /** Error reported to Dart as a PlatformException. */
    private static class PluginException extends Exception {
        final String code;
        PluginException(String code, String message) {
            super(message);
            this.code = code;
        }
    }

    // Everything except setLogLevel runs on [worker], never on the platform (main) thread: the calls below block on the
    // codecs and on the processing thread, and blocking the main thread freezes the UI (ANR). Replies are posted back
    // to the main thread, as the engine requires. The single worker keeps calls in order.
    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private final ExecutorService worker = Executors.newSingleThreadExecutor();

    private static final long CODEC_TIMEOUT_NS = TimeUnit.SECONDS.toNanos(10);
    private static final long ENQUEUE_TIMEOUT_NS = TimeUnit.SECONDS.toNanos(30);
    private static final long FINISH_TIMEOUT_SECONDS = 60;

    @Override
    public void onMethodCall(MethodCall call, MethodChannel.Result result) {
        switch (call.method) {
            case "setLogLevel":
                result.success(null);
                return;
            case "setup":
            case "appendVideoFrame":
            case "appendAudioFrame":
            case "finish":
                break;
            default:
                result.notImplemented();
                return;
        }
        try {
            worker.execute(() -> {
                try {
                    handleCall(call);
                    mainHandler.post(() -> result.success(null));
                } catch (PluginException e) {
                    mainHandler.post(() -> result.error(e.code, e.getMessage(), null));
                } catch (Exception e) {
                    StringWriter sw = new StringWriter();
                    e.printStackTrace(new PrintWriter(sw));
                    String stackTrace = sw.toString();
                    mainHandler.post(() -> result.error("androidException", e.toString(), stackTrace));
                }
            });
        } catch (RejectedExecutionException e) {
            result.error("androidException", "Plugin is detached", null);
        }
    }

    private void handleCall(MethodCall call) throws Exception {
        switch (call.method) {
            case "setup":
                setup(call);
                break;
            case "appendVideoFrame":
            {
                throwIfNotRunning();
                byte[] rawRgba = call.argument("rawRgba");
                // Convert RGBA to YUV420 here rather than in the processing thread (better throughput).
                enqueue(new InputData(InputData.DataType.VIDEO, rgbaToYuv420Planar(rawRgba, mWidth, mHeight)));
                break;
            }
            case "appendAudioFrame":
            {
                throwIfNotRunning();
                byte[] rawPcmArray = call.argument("rawPcm");
                enqueue(new InputData(InputData.DataType.AUDIO, rawPcmArray));
                break;
            }
            case "finish":
                finish();
                break;
        }
    }

    private void setup(MethodCall call) throws Exception {
        // Stop a previous run and drop whatever it left behind.
        stopProcessingThread();
        releaseQuietly();
        inputQueue.clear();
        videoQueue.clear();
        audioQueue.clear();
        processingResult = null;

        int width =         call.argument("width");
        int height =        call.argument("height");
        int fps =           call.argument("fps");
        int videoBitrate =  call.argument("videoBitrate");
        int audioChannels = call.argument("audioChannels");
        int audioBitrate =  call.argument("audioBitrate");
        int sampleRate =    call.argument("sampleRate");
        String filepath =   call.argument("filepath");

        mFps = fps;
        mHeight = height;
        mWidth = width;
        mAudioChannels = audioChannels;
        mVideoFrameIdx = 0;
        mAudioFrameIdx = 0;
        mMuxerStarted = false;
        mTrackCount = 0;

        try {
            Log.i(TAG, "calling new MediaMuxer()");
            mMediaMuxer = new MediaMuxer(filepath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4);

            if (width != 0 && height != 0) {
                int colorFormat = getColorFormat();
                if (!isColorFormatSupported("video/avc", colorFormat)) {
                    throw new PluginException("UnsupportedColorFormat", "COLOR_FormatYUV420Flexible is not supported");
                }

                Log.i(TAG, "calling MediaFormat.createVideoFormat()");
                MediaFormat videoFormat = MediaFormat.createVideoFormat("video/avc", width, height);
                videoFormat.setInteger(MediaFormat.KEY_BIT_RATE, videoBitrate);
                videoFormat.setInteger(MediaFormat.KEY_FRAME_RATE, fps);
                videoFormat.setInteger(MediaFormat.KEY_COLOR_FORMAT, colorFormat);
                videoFormat.setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1);

                mVideoEncoder = MediaCodec.createEncoderByType("video/avc");
                Log.i(TAG, "calling mVideoEncoder.configure()");
                mVideoEncoder.configure(videoFormat, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE);
                try {
                    Log.i(TAG, "calling mVideoEncoder.start()");
                    mVideoEncoder.start();
                } catch (Exception e) {
                    throw new PluginException("Hardware", "Could not start video encoder. Check logs.");
                }
            }

            if (audioChannels != 0 && sampleRate != 0) {
                int audioProfile = MediaCodecInfo.CodecProfileLevel.AACObjectLC;
                if (!isAudioFormatSupported(MediaFormat.MIMETYPE_AUDIO_AAC, sampleRate, audioProfile)) {
                    throw new PluginException("UnsupportedAudioFormat", "AAC audio is not supported");
                }

                Log.i(TAG, "calling MediaFormat.createAudioFormat()");
                MediaFormat audioFormat = MediaFormat.createAudioFormat(MediaFormat.MIMETYPE_AUDIO_AAC, sampleRate, audioChannels);
                audioFormat.setInteger(MediaFormat.KEY_BIT_RATE, audioBitrate);
                audioFormat.setInteger(MediaFormat.KEY_AAC_PROFILE, audioProfile);

                mAudioEncoder = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC);
                Log.i(TAG, "calling mAudioEncoder.configure()");
                mAudioEncoder.configure(audioFormat, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE);
                try {
                    Log.i(TAG, "calling mAudioEncoder.start()");
                    mAudioEncoder.start();
                } catch (Exception e) {
                    throw new PluginException("Hardware", "Could not start audio encoder. Check logs.");
                }
            }
        } catch (Exception e) {
            releaseQuietly(); // do not leak codecs or the muxer when setup fails
            throw e;
        }

        startProcessingThread();
    }

    private void finish() throws Exception {
        if (processingResult == null) { // setup never completed: just release what is left
            releaseQuietly();
            return;
        }
        throwIfNotRunning();
        enqueue(new InputData(InputData.DataType.STOP, null));
        try {
            processingResult.get(FINISH_TIMEOUT_SECONDS, TimeUnit.SECONDS);
        } catch (TimeoutException e) {
            if (processingThread != null) processingThread.interrupt();
            throw new PluginException("Timeout", "Encoder did not finish in " + FINISH_TIMEOUT_SECONDS + " s");
        }
    }

    /** Throws when the processing thread failed, finished, or was never started. */
    private void throwIfNotRunning() throws Exception {
        CompletableFuture<Void> r = processingResult;
        if (r == null) throw new PluginException("NotSetUp", "Encoder is not set up");
        if (r.isDone()) {
            r.get(); // rethrows the processing error, if any
            throw new PluginException("Finished", "Encoder already finished");
        }
    }

    /** Queues input without blocking forever when the processing thread is stuck or dead. */
    private void enqueue(InputData data) throws Exception {
        long deadline = System.nanoTime() + ENQUEUE_TIMEOUT_NS;
        while (!inputQueue.offer(data, 100, TimeUnit.MILLISECONDS)) {
            throwIfNotRunning();
            if (System.nanoTime() > deadline) {
                if (processingThread != null) processingThread.interrupt();
                throw new PluginException("Timeout", "Encoder input queue is stuck");
            }
        }
    }

    private void stopProcessingThread() throws InterruptedException {
        Thread t = processingThread;
        if (t != null && t.isAlive()) {
            if (!inputQueue.offer(new InputData(InputData.DataType.STOP, null), 1, TimeUnit.SECONDS)) {
                t.interrupt();
            }
            t.join(5000);
            if (t.isAlive()) {
                t.interrupt();
                t.join(2000);
            }
        }
        processingThread = null;
    }

    private void releaseCodec(MediaCodec codec) {
        if (codec == null) return;
        try { codec.stop(); } catch (Exception ignored) { }
        try { codec.release(); } catch (Exception ignored) { }
    }

    private void releaseQuietly() {
        releaseCodec(mVideoEncoder);
        mVideoEncoder = null;
        releaseCodec(mAudioEncoder);
        mAudioEncoder = null;
        if (mMediaMuxer != null) {
            if (mMuxerStarted) {
                try { mMediaMuxer.stop(); } catch (Exception ignored) { }
            }
            try { mMediaMuxer.release(); } catch (Exception ignored) { }
            mMediaMuxer = null;
        }
        mMuxerStarted = false;
    }

    private void startProcessingThread() {
        final CompletableFuture<Void> result = new CompletableFuture<>();
        processingResult = result;
        processingThread = new Thread(() -> {
            try {
                while (true) {
                    InputData inputData = inputQueue.take(); // Blocks if queue is empty
                    if (inputData.type == InputData.DataType.STOP) {
                        break;
                    } else if (inputData.type == InputData.DataType.VIDEO) {
                        feedVideoEncoder(inputData.data);
                        drainEncoder(mVideoEncoder, false);
                    } else if (inputData.type == InputData.DataType.AUDIO) {
                        feedAudioEncoder(inputData.data);
                        drainEncoder(mAudioEncoder, false);
                    }
                }
                // Finalize encoders
                if (mVideoEncoder != null) {
                    drainEncoder(mVideoEncoder, true);
                }
                if (mAudioEncoder != null) {
                    drainEncoder(mAudioEncoder, true);
                }
                if (mMediaMuxer != null && mMuxerStarted) {
                    processQueues();
                }
                releaseQuietly();
                result.complete(null);
            } catch (Exception e) {
                Log.e(TAG, "Error in processing thread", e);
                releaseQuietly();
                inputQueue.clear();  // release input threads
                result.completeExceptionally(e);
            }
        }, "FQVE-processing");
        processingThread.start();
    }

    /**
     * Waits for a free input buffer. While waiting it drains the encoder: a codec whose output is not collected
     * stops accepting input, which used to block this thread (and, through it, the whole app) forever.
     */
    private int dequeueInput(MediaCodec encoder) {
        long deadline = System.nanoTime() + CODEC_TIMEOUT_NS;
        while (true) {
            int idx = encoder.dequeueInputBuffer(10000);
            if (idx >= 0) return idx;
            drainEncoder(encoder, false);
            if (System.nanoTime() > deadline) {
                throw new IllegalStateException("Encoder did not accept input in time");
            }
        }
    }

    private void feedVideoEncoder(byte[] yuv420) throws Exception {
        long presentationTime = mVideoFrameIdx * 1000000L / mFps;

        int inIdx = dequeueInput(mVideoEncoder);
        ByteBuffer buffer = mVideoEncoder.getInputBuffer(inIdx);
        int size = buffer.capacity();
        Image image = mVideoEncoder.getInputImage(inIdx);
        fillImage(image, yuv420, mWidth, mHeight);
        mVideoEncoder.queueInputBuffer(inIdx, 0, size, presentationTime, 0);

        mVideoFrameIdx++;
    }

    private void feedAudioEncoder(byte[] rawPcmArray) throws Exception {
        int offset = 0;
        while (offset < rawPcmArray.length) {
            int inIdx = dequeueInput(mAudioEncoder);
            ByteBuffer buf = mAudioEncoder.getInputBuffer(inIdx);
            buf.clear();

            // Push as many bytes as the encoder allows
            int toWrite = Math.min(rawPcmArray.length - offset, buf.remaining());
            buf.put(rawPcmArray, offset, toWrite);

            long beginTime = mAudioFrameIdx * 1000000L / mFps;
            long duration = 1000000L / mFps;
            long presentationTime = beginTime + (duration * offset / rawPcmArray.length);

            mAudioEncoder.queueInputBuffer(inIdx, 0, toWrite, presentationTime, 0);
            offset += toWrite;
        }

        mAudioFrameIdx++;
    }

    private boolean isColorFormatSupported(String mimeType, int desiredColorFormat) {
        MediaCodecInfo codecInfo = getCodecInfo(mimeType);
        if (codecInfo == null) {
            return false;
        }

        MediaCodecInfo.CodecCapabilities capabilities = codecInfo.getCapabilitiesForType(mimeType);
        for (int colorFormat : capabilities.colorFormats) {
            if (colorFormat == desiredColorFormat) {
                return true;
            }
        }

        return false;
    }

    private boolean isAudioFormatSupported(String mimeType, int sampleRate, int profile) {
        MediaCodecInfo codecInfo = getCodecInfo(mimeType);
        if (codecInfo == null) {
            return false;
        }

        MediaCodecInfo.CodecCapabilities capabilities = codecInfo.getCapabilitiesForType(mimeType);

        // Check if sample rate is supported
        boolean isSampleRateSupported = false;
        for (int rate : capabilities.getAudioCapabilities().getSupportedSampleRates()) {
            if (rate == sampleRate) {
                isSampleRateSupported = true;
                break;
            }
        }

        // Check if profile is supported
        boolean isProfileSupported = (capabilities.profileLevels != null);
        for (MediaCodecInfo.CodecProfileLevel level : capabilities.profileLevels) {
            if (level.profile == profile) {
                isProfileSupported = true;
                break;
            }
        }

        return isSampleRateSupported && isProfileSupported;
    }

    private MediaCodecInfo getCodecInfo(String mimeType) {
        MediaCodecList codecList = new MediaCodecList(MediaCodecList.ALL_CODECS);
        for (MediaCodecInfo codecInfo : codecList.getCodecInfos()) {
            if (!codecInfo.isEncoder()) {
                continue;
            }
            String[] types = codecInfo.getSupportedTypes();
            for (String type : types) {
                if (type.equalsIgnoreCase(mimeType)) {
                    return codecInfo;
                }
            }
        }
        return null;
    }

    private byte[] rgbaToYuv420Planar(byte[] rgba, int width, int height) {
        final int frameSize = width * height;

        int yIndex = 0;
        int uIndex = frameSize;
        int vIndex = frameSize + (frameSize / 4);

        byte[] yuv420 = new byte[width * height * 3 / 2];

        int r, g, b, y, u, v;
        for (int j = 0; j < height; j++) {
            for (int i = 0; i < width; i++) {
                r = rgba[j * width * 4 + i * 4] & 0xFF;
                g = rgba[j * width * 4 + i * 4 + 1] & 0xFF;
                b = rgba[j * width * 4 + i * 4 + 2] & 0xFF;

                // RGB to YUV formula
                y = ((66 * r + 129 * g + 25 * b + 128) >> 8) + 16;
                u = ((-38 * r - 74 * g + 112 * b + 128) >> 8) + 128;
                v = ((112 * r - 94 * g - 18 * b + 128) >> 8) + 128;

                yuv420[yIndex++] = (byte) Math.max(0, Math.min(255, y));
                if (j % 2 == 0 && i % 2 == 0) {
                    yuv420[uIndex++] = (byte) Math.max(0, Math.min(255, u));
                    yuv420[vIndex++] = (byte) Math.max(0, Math.min(255, v));
                }
            }
        }

        return yuv420;
    }

    private void fillImage(Image image, byte[] yuv420, int width, int height) {
        Image.Plane[] planes = image.getPlanes();

        // Fill Y plane
        ByteBuffer yBuffer = planes[0].getBuffer();
        int yRowStride = planes[0].getRowStride();
        int yPixelStride = planes[0].getPixelStride();
        int yOffset = 0;
        for (int i = 0; i < height; i++) {
            int yPos = i * yRowStride;
            yBuffer.position(yPos);
            for (int j = 0; j < width; j++) {
                yBuffer.put(yPos + j * yPixelStride, yuv420[yOffset++]);
            }
        }

        // Fill U plane
        ByteBuffer uBuffer = planes[1].getBuffer();
        int uRowStride = planes[1].getRowStride();
        int uPixelStride = planes[1].getPixelStride();
        int uHeight = height / 2;
        int uWidth = width / 2;
        int uOffset = width * height;
        for (int i = 0; i < uHeight; i++) {
            int uPos = i * uRowStride;
            uBuffer.position(uPos);
            for (int j = 0; j < uWidth; j++) {
                uBuffer.put(uPos + j * uPixelStride, yuv420[uOffset++]);
            }
        }

        // Fill V plane
        ByteBuffer vBuffer = planes[2].getBuffer();
        int vRowStride = planes[2].getRowStride();
        int vPixelStride = planes[2].getPixelStride();
        int vHeight = height / 2;
        int vWidth = width / 2;
        int vOffset = width * height + (width / 2) * (height / 2);
        for (int i = 0; i < vHeight; i++) {
            int vPos = i * vRowStride;
            vBuffer.position(vPos);
            for (int j = 0; j < vWidth; j++) {
                vBuffer.put(vPos + j * vPixelStride, yuv420[vOffset++]);
            }
        }
    }

    private int getColorFormat() {
        return MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible;
    }

    private void signalEndOfStream(MediaCodec encoder) {
        long deadline = System.nanoTime() + CODEC_TIMEOUT_NS;
        while (System.nanoTime() < deadline) {
            int inputBufferIndex = encoder.dequeueInputBuffer(10000);
            if (inputBufferIndex >= 0) {
                // No data, but signal end of stream through the buffer flag.
                encoder.queueInputBuffer(inputBufferIndex, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM);
                return;
            }
            drainEncoder(encoder, false);
        }
        throw new IllegalStateException("Could not signal end of stream");
    }

    private int expectedTrackCount() {
        if (mAudioChannels > 0 && mWidth > 0) {
            return 2;
        } else {
            return 1;
        }
    }

    private void processQueues() {
        for (int i = 0; i < 2; i++) {
            Queue<EncodedData> queue = i == 0 ? videoQueue : audioQueue;
            int trackIndex = i == 0 ? mVideoTrackIndex : mAudioTrackIndex;
            while (!queue.isEmpty()) {
                EncodedData data = queue.poll();
                ByteBuffer byteBuffer = data.byteBuffer;
                MediaCodec.BufferInfo bufferInfo = data.bufferInfo;

                byteBuffer.position(bufferInfo.offset);
                byteBuffer.limit(bufferInfo.offset + bufferInfo.size);
                mMediaMuxer.writeSampleData(trackIndex, byteBuffer, bufferInfo);
            }
        }
    }

    /**
     * Extracts all pending data from the encoder and feeds it to the muxer. Samples are copied before the codec
     * buffer is released, and queued until the muxer has all its tracks.
     *
     * @param endOfStream If true, signals end-of-stream to the encoder and waits (at most 10 s) for it.
     */
    private void drainEncoder(MediaCodec encoder, boolean endOfStream) {
        final int TIMEOUT_USEC = endOfStream ? 10000 : 0;
        if (endOfStream) {
            signalEndOfStream(encoder);
        }
        final long deadline = System.nanoTime() + CODEC_TIMEOUT_NS;

        MediaCodec.BufferInfo bufferInfo = new MediaCodec.BufferInfo();

        while (true) {
            int encoderStatus = encoder.dequeueOutputBuffer(bufferInfo, TIMEOUT_USEC);

            if (encoderStatus == MediaCodec.INFO_TRY_AGAIN_LATER) {
                if (!endOfStream) {
                    break;
                }
                if (System.nanoTime() > deadline) {
                    throw new IllegalStateException("Encoder did not reach end of stream in time");
                }
            } else if (encoderStatus == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                MediaFormat newFormat = encoder.getOutputFormat();
                Log.i(TAG, "calling mMediaMuxer.addTrack()");
                if (encoder == mVideoEncoder) {
                    mVideoTrackIndex = mMediaMuxer.addTrack(newFormat);
                } else {
                    mAudioTrackIndex = mMediaMuxer.addTrack(newFormat);
                }
                mTrackCount++;
                if (mTrackCount == expectedTrackCount()) {
                    Log.i(TAG, "calling mMediaMuxer.start()");
                    mMediaMuxer.start();
                    mMuxerStarted = true;
                    processQueues(); // samples that arrived before the last track
                }
            } else if (encoderStatus < 0) {
                Log.e(TAG, "encoderStatus < 0");
            } else {
                ByteBuffer encodedData = encoder.getOutputBuffer(encoderStatus);
                if (encodedData == null) {
                    throw new RuntimeException("encoderOutputBuffer " + encoderStatus + " was null");
                }

                if ((bufferInfo.flags & MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0) {
                    // Ignore codec config data.
                    bufferInfo.size = 0;
                }

                if (bufferInfo.size != 0) {
                    // Copy: the codec reuses its buffer and BufferInfo once the output buffer is released.
                    ByteBuffer copy = ByteBuffer.allocate(bufferInfo.size);
                    encodedData.position(bufferInfo.offset);
                    encodedData.limit(bufferInfo.offset + bufferInfo.size);
                    copy.put(encodedData);
                    copy.flip();
                    MediaCodec.BufferInfo info = new MediaCodec.BufferInfo();
                    info.set(0, bufferInfo.size, bufferInfo.presentationTimeUs, bufferInfo.flags);

                    EncodedData data = new EncodedData(copy, info);
                    if (encoder == mVideoEncoder) {
                        videoQueue.add(data);
                    } else {
                        audioQueue.add(data);
                    }
                    if (mMuxerStarted) {
                        processQueues();
                    }
                }

                encoder.releaseOutputBuffer(encoderStatus, false);

                if ((bufferInfo.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                    break;
                }
            }
        }
    }
}
