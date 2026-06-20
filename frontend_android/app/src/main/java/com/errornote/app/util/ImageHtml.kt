package com.errornote.app.util

import android.content.ContentResolver
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.net.Uri
import androidx.exifinterface.media.ExifInterface
import kotlin.math.max
import kotlin.math.min

/** 图片裁剪、压缩并保存为本地文件，HTML 仅引用文件名 */
object ImageHtml {

    private const val MAX_WIDTH = 720
    private const val JPEG_QUALITY = 80
    private const val MAX_BYTES = 350 * 1024
    private const val DECODE_MAX = 1280

    fun buildImageHtml(fileName: String): String =
        """<p><img src="$fileName" alt="题目图片" style="max-width:100%;height:auto;border-radius:6px;" /></p>"""

    fun appendImageHtml(existing: String, imageHtml: String): String {
        return if (existing.isBlank()) imageHtml else existing + imageHtml
    }

    fun countImages(html: String): Int =
        Regex("<img\\s", RegexOption.IGNORE_CASE).findAll(html).count()

    fun loadBitmapFromUri(resolver: ContentResolver, uri: Uri): Bitmap {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds) }
        resolver.openInputStream(uri)?.use { stream ->
            val options = BitmapFactory.Options().apply {
                inSampleSize = calculateInSampleSize(
                    bounds.outWidth, bounds.outHeight, DECODE_MAX, DECODE_MAX
                )
            }
            BitmapFactory.decodeStream(stream, null, options)?.let { bmp ->
                return applyExifRotation(resolver, uri, bmp)
            }
        }
        throw IllegalArgumentException("无法读取图片")
    }

    /** 裁剪、旋转后保存到本地，返回 img 标签 HTML */
    fun cropRotateAndSave(
        context: Context,
        source: Bitmap,
        rotationDegrees: Float,
        cropLeft: Float,
        cropTop: Float,
        cropRight: Float,
        cropBottom: Float
    ): String {
        var rotated: Bitmap? = null
        var cropped: Bitmap? = null
        var scaled: Bitmap? = null
        try {
            rotated = if (rotationDegrees % 360f == 0f) {
                source
            } else {
                val matrix = Matrix().apply { postRotate(rotationDegrees) }
                Bitmap.createBitmap(source, 0, 0, source.width, source.height, matrix, true)
            }

            val l = (cropLeft.coerceIn(0f, 1f) * rotated.width).toInt()
            val t = (cropTop.coerceIn(0f, 1f) * rotated.height).toInt()
            val r = (cropRight.coerceIn(0f, 1f) * rotated.width).toInt()
            val b = (cropBottom.coerceIn(0f, 1f) * rotated.height).toInt()
            val safeL = l.coerceIn(0, rotated.width - 1)
            val safeT = t.coerceIn(0, rotated.height - 1)
            val safeW = max(1, min(r - l, rotated.width - safeL))
            val safeH = max(1, min(b - t, rotated.height - safeT))

            cropped = Bitmap.createBitmap(rotated, safeL, safeT, safeW, safeH)
            scaled = scaleDown(cropped, MAX_WIDTH)
            val fileName = compressAndSave(context, scaled)
            return buildImageHtml(fileName)
        } finally {
            if (rotated != null && rotated !== source) rotated.recycle()
            cropped?.recycle()
            if (scaled != null && scaled !== cropped) scaled.recycle()
        }
    }

    private fun scaleDown(bitmap: Bitmap, maxWidth: Int): Bitmap {
        if (bitmap.width <= maxWidth) return bitmap
        val h = (bitmap.height * maxWidth / bitmap.width)
        return Bitmap.createScaledBitmap(bitmap, maxWidth, h, true)
    }

    private fun compressAndSave(context: Context, bitmap: Bitmap): String {
        var quality = JPEG_QUALITY
        while (quality >= 45) {
            val fileName = ImageStorage.saveJpeg(context, bitmap, quality)
            val size = ImageStorage.resolveFile(context, fileName)?.length() ?: 0L
            if (size <= MAX_BYTES) return fileName
            ImageStorage.resolveFile(context, fileName)?.delete()
            quality -= 10
        }
        throw IllegalArgumentException("图片过大，请缩小裁剪区域后重试")
    }

    private fun calculateInSampleSize(w: Int, h: Int, maxW: Int, maxH: Int): Int {
        var sample = 1
        if (w > maxW || h > maxH) {
            var halfW = w / 2
            var halfH = h / 2
            while (halfW / sample >= maxW && halfH / sample >= maxH) {
                sample *= 2
            }
        }
        return sample
    }

    private fun applyExifRotation(resolver: ContentResolver, uri: Uri, bitmap: Bitmap): Bitmap {
        val rotation = try {
            resolver.openInputStream(uri)?.use { ExifInterface(it).rotationDegrees } ?: 0
        } catch (_: Exception) {
            0
        }
        if (rotation == 0) return bitmap
        val matrix = Matrix().apply { postRotate(rotation.toFloat()) }
        return Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
    }
}

data class NormalizedCropRect(
    val left: Float = 0.08f,
    val top: Float = 0.08f,
    val right: Float = 0.92f,
    val bottom: Float = 0.92f
) {
    fun clamp(minSize: Float = 0.15f): NormalizedCropRect {
        var l = left.coerceIn(0f, 1f)
        var t = top.coerceIn(0f, 1f)
        var r = right.coerceIn(0f, 1f)
        var b = bottom.coerceIn(0f, 1f)
        if (r - l < minSize) r = (l + minSize).coerceAtMost(1f)
        if (b - t < minSize) b = (t + minSize).coerceAtMost(1f)
        return NormalizedCropRect(l, t, r, b)
    }
}

enum class ImageTargetField { TITLE, ANSWER, ANALYSIS }
