package com.errornote.app.util

import android.content.Context
import android.graphics.Bitmap
import java.io.File
import java.io.FileOutputStream

/** 错题图片本地存储（避免 Base64 撑爆内存） */
object ImageStorage {

    private const val DIR_NAME = "local-images"

    fun imageDir(context: Context): File {
        val dir = File(context.filesDir, DIR_NAME)
        if (!dir.exists()) dir.mkdirs()
        return dir
    }

    fun webViewBaseUrl(context: Context): String =
        "file://${imageDir(context).absolutePath}/"

    fun saveJpeg(context: Context, bitmap: Bitmap, quality: Int = 82): String {
        val name = "img_${System.currentTimeMillis()}.jpg"
        val file = File(imageDir(context), name)
        FileOutputStream(file).use { out ->
            bitmap.compress(Bitmap.CompressFormat.JPEG, quality, out)
        }
        return name
    }

    fun resolveFile(context: Context, fileName: String): File? {
        if (fileName.isBlank() || fileName.contains("..") || fileName.contains('/')) return null
        val file = File(imageDir(context), fileName)
        return file.takeIf { it.exists() }
    }
}
