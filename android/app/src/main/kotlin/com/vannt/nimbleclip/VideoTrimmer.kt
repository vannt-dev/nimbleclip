package com.vannt.nimbleclip

import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.Closeable
import java.io.File
import java.io.IOException
import java.nio.ByteBuffer
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean

class TrimCancelledException : Exception("cancelled")

/**
 * Cuts a part out of a video by copying its picture and sound as they are.
 *
 * Nothing is encoded again, so nothing is lost. A decoder can only start at a
 * key frame, though, so the part begins at the last one at or before the start
 * asked for, and the caller is told where that was.
 */
object VideoTrimmer {
    class Request(
        val sourcePath: String,
        val startMs: Long,
        /** Null keeps everything to the end of the video. */
        val endMs: Long?,
        val outputPath: String,
        val jobId: String,
    )

    class Result(val startMs: Long, val format: String)

    /**
     * How many frames in a row have to lie past the end before the cut is over.
     * Frames are stored in the order they are decoded, not shown, and no codec
     * here holds back more than sixteen.
     */
    private const val MAX_REORDERED_FRAMES = 16

    /** The room for one frame. The file says how much it needs; not taken at its word. */
    private const val MIN_SAMPLE_BYTES = 4 shl 20
    private const val MAX_SAMPLE_BYTES = 32 shl 20

    /** Less free space than this after a failed write is taken as its reason. */
    private const val LOW_SPACE_BYTES = 8L shl 20

    private val running = ConcurrentHashMap<String, AtomicBoolean>()

    /**
     * Makes [jobId] known to [cancel]. Called before the work is handed to
     * another thread, so that a cancel sent right after it is not missed.
     */
    fun register(jobId: String) {
        running[jobId] = AtomicBoolean(false)
    }

    fun cancel(jobId: String) {
        running[jobId]?.set(true)
    }

    fun durationMs(path: String): Long = openTrack(path, "video/").orNoVideo().use {
        val durationUs = it.durationUs ?: throw IOException("the video does not say how long it is")
        durationUs / 1000
    }

    /** Where a part asked to start at [startMs] would start. */
    fun keyFrameBefore(path: String, startMs: Long): Long =
        openTrack(path, "video/").orNoVideo().use {
            it.extractor.seekTo(startMs * 1000, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
            it.extractor.sampleTime.coerceAtLeast(0) / 1000
        }

    /** Removes its own output unless the whole part was written. */
    fun trim(request: Request, onProgress: (Double) -> Unit): Result {
        val cancelled = running[request.jobId] ?: AtomicBoolean(false)
        val output = File(request.outputPath)
        var written = false
        try {
            return copyPart(request, cancelled, onProgress).also { written = true }
        } catch (error: TrimCancelledException) {
            throw error
        } catch (error: Exception) {
            // The muxer reports a full disk as "failed to stop" and the like.
            val free = output.absoluteFile.parentFile?.usableSpace ?: Long.MAX_VALUE
            if (free < LOW_SPACE_BYTES) throw IOException("no space left on device", error)
            throw error
        } finally {
            running.remove(request.jobId)
            if (!written) output.delete()
        }
    }

    private fun copyPart(
        request: Request,
        cancelled: AtomicBoolean,
        onProgress: (Double) -> Unit,
    ): Result = openTrack(request.sourcePath, "video/").orNoVideo().use { video ->
        // Read apart from the picture, so that each can move at its own pace.
        openTrack(request.sourcePath, "audio/").use { audio ->
            val end = request.endMs?.let { endOfPicture(video, it * 1000, cancelled) }
            val endUs = end?.endUs ?: Long.MAX_VALUE

            video.extractor.seekTo(request.startMs * 1000, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
            val startUs = video.extractor.sampleTime
            if (video.isAtEnd || startUs >= endUs) throw IOException("no picture in this part")
            audio?.extractor?.seekTo(
                startUs.coerceAtLeast(0),
                MediaExtractor.SEEK_TO_PREVIOUS_SYNC,
            )

            val isWebm = video.mime == MediaFormat.MIMETYPE_VIDEO_VP8 ||
                video.mime == MediaFormat.MIMETYPE_VIDEO_VP9
            val muxer = MediaMuxer(
                request.outputPath,
                if (isWebm) {
                    MediaMuxer.OutputFormat.MUXER_OUTPUT_WEBM
                } else {
                    MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4
                },
            )
            try {
                if (!isWebm) video.rotation?.let(muxer::setOrientationHint)
                val feeds = listOfNotNull(
                    Feed(video, muxer.addTrack(video.format), startUs, endUs, end?.lastSampleUs),
                    audio?.let { Feed(it, muxer.addTrack(it.format), startUs, endUs, null) },
                )
                val lengthUs = minOf(endUs, video.durationUs ?: endUs) - startUs
                muxer.start()
                copySamples(feeds, muxer, cancelled) { copiedUs ->
                    onProgress(copiedUs.toDouble() / lengthUs.coerceAtLeast(1))
                }
                muxer.stop()
            } finally {
                // It stops itself first when it was not, and throws when that
                // fails, which would hide what went wrong before it.
                runCatching { muxer.release() }
            }
            Result(startUs.coerceAtLeast(0) / 1000, if (isWebm) "webm" else "mp4")
        }
    }

    /** Copies from whichever track is behind, so the two end up side by side in the file. */
    private fun copySamples(
        feeds: List<Feed>,
        muxer: MediaMuxer,
        cancelled: AtomicBoolean,
        onCopied: (Long) -> Unit,
    ) {
        val size = feeds.maxOf { it.track.maxSampleBytes }
        val buffer = ByteBuffer.allocateDirect(size.coerceIn(MIN_SAMPLE_BYTES, MAX_SAMPLE_BYTES))
        while (true) {
            if (cancelled.get()) throw TrimCancelledException()
            val feed = feeds.filterNot { it.isDone }.minByOrNull { it.positionUs } ?: break
            feed.copyNext(muxer, buffer)
            onCopied(feed.positionUs)
        }
    }

    /** Where the picture of a part ends: the last frame stored, and the time the sound runs to. */
    private class End(val lastSampleUs: Long, val endUs: Long)

    /**
     * Finds where to stop so that every frame shown before [endUs] is there.
     *
     * Frames are stored in the order they are decoded, so some that are shown
     * after [endUs] are stored ahead of the last one needed. Those cannot be
     * left out, and stopping there would leave gaps between them: the part goes
     * on until the frames that belong in between are there too, which is up to
     * about half a second.
     */
    private fun endOfPicture(video: Track, endUs: Long, cancelled: AtomicBoolean): End {
        val extractor = video.extractor
        extractor.seekTo(endUs - 1, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
        var last: Long? = null
        // The latest frame shown, of the part so far and of all that was read.
        var lastShownUs = Long.MIN_VALUE
        var latestUs = Long.MIN_VALUE
        var beyond = 0
        while (!video.isAtEnd && beyond < MAX_REORDERED_FRAMES) {
            if (cancelled.get()) throw TrimCancelledException()
            val timeUs = extractor.sampleTime
            latestUs = maxOf(latestUs, timeUs)
            if (timeUs < endUs || timeUs < lastShownUs) {
                last = timeUs
                lastShownUs = latestUs
                beyond = 0
            } else {
                beyond++
            }
            if (!extractor.advance()) break
        }
        if (last == null) throw IOException("no picture in this part")
        return End(last, maxOf(endUs, lastShownUs + 1))
    }

    /** One track on its way from the video into the part. */
    private class Feed(
        val track: Track,
        private val outputTrack: Int,
        private val startUs: Long,
        private val endUs: Long,
        /** The sample to stop after; without one, stops at the first past the end. */
        private val lastSampleUs: Long?,
    ) {
        private val info = MediaCodec.BufferInfo()

        /** How far into the part this track has come. */
        var positionUs = 0L
            private set
        var isDone = false
            private set

        fun copyNext(muxer: MediaMuxer, buffer: ByteBuffer) {
            val extractor = track.extractor
            val timeUs = extractor.sampleTime
            if (track.isAtEnd || (lastSampleUs == null && timeUs >= endUs)) {
                isDone = true
                return
            }
            // Stored after the key frame but shown before it: it needs frames
            // that are not in the part.
            if (timeUs >= startUs) {
                val size = extractor.readSampleData(buffer, 0)
                if (size < 0) {
                    isDone = true
                    return
                }
                val isKeyFrame = extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC != 0
                positionUs = timeUs - startUs
                info.set(
                    0,
                    size,
                    positionUs,
                    if (isKeyFrame) MediaCodec.BUFFER_FLAG_KEY_FRAME else 0,
                )
                muxer.writeSampleData(outputTrack, buffer, info)
            }
            if (timeUs == lastSampleUs || !extractor.advance()) isDone = true
        }
    }

    private class Track(val extractor: MediaExtractor, val format: MediaFormat) : Closeable {
        val mime: String get() = format.getString(MediaFormat.KEY_MIME).orEmpty()
        val durationUs: Long?
            get() = if (format.containsKey(MediaFormat.KEY_DURATION)) {
                format.getLong(MediaFormat.KEY_DURATION).takeIf { it > 0 }
            } else {
                null
            }
        val maxSampleBytes: Int
            get() = if (format.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE)) {
                format.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE)
            } else {
                0
            }

        /**
         * Whether every sample was read. The time does not tell: it is -1 then,
         * but the sound of many videos starts below zero, with samples that only
         * warm up the decoder.
         */
        val isAtEnd: Boolean get() = extractor.sampleTrackIndex < 0

        /** The quarter turns the video is shown with, which the muxer has to be told. */
        val rotation: Int?
            get() = if (format.containsKey(MediaFormat.KEY_ROTATION)) {
                format.getInteger(MediaFormat.KEY_ROTATION).takeIf { it in setOf(90, 180, 270) }
            } else {
                null
            }

        override fun close() = extractor.release()
    }

    private fun Track?.orNoVideo(): Track = this ?: throw IOException("no video in this file")

    /** Opens the first track in [path] whose type starts with [kind], or null without one. */
    private fun openTrack(path: String, kind: String): Track? {
        val extractor = MediaExtractor()
        var found: Track? = null
        try {
            extractor.setDataSource(path)
            for (index in 0 until extractor.trackCount) {
                val format = extractor.getTrackFormat(index)
                if (format.getString(MediaFormat.KEY_MIME)?.startsWith(kind) != true) continue
                extractor.selectTrack(index)
                found = Track(extractor, format)
                break
            }
        } finally {
            if (found == null) extractor.release()
        }
        return found
    }
}
