package com.errornote.app.ui.screens

import android.graphics.Bitmap
import android.net.Uri
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectDragGestures
import androidx.compose.foundation.layout.*
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.errornote.app.util.ImageHtml
import com.errornote.app.util.NormalizedCropRect
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlin.math.hypot
import kotlin.math.min

private enum class CropHandle { NONE, MOVE, TOP_LEFT, TOP_RIGHT, BOTTOM_LEFT, BOTTOM_RIGHT }

/** 全屏图片调整：自由裁剪框 + 旋转，用于拍照/相册导入错题 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ImageAdjustScreen(
    sourceUri: Uri,
    onDismiss: () -> Unit,
    onConfirm: (String) -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var bitmap by remember { mutableStateOf<Bitmap?>(null) }
    var loadError by remember { mutableStateOf<String?>(null) }
    var rotation by remember { mutableFloatStateOf(0f) }
    var crop by remember { mutableStateOf(NormalizedCropRect()) }
    var containerSize by remember { mutableStateOf(IntSize.Zero) }
    var processing by remember { mutableStateOf(false) }

    LaunchedEffect(sourceUri) {
        loadError = null
        bitmap = try {
            withContext(Dispatchers.IO) {
                ImageHtml.loadBitmapFromUri(context.contentResolver, sourceUri)
            }
        } catch (e: Exception) {
            loadError = e.message ?: "图片加载失败"
            null
        }
    }

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false)
    ) {
        Surface(Modifier.fillMaxSize()) {
            Column(Modifier.fillMaxSize()) {
                TopAppBar(
                    title = { Text("调整图片") },
                    navigationIcon = {
                        IconButton(onClick = onDismiss) {
                            Icon(Icons.Default.Close, "取消")
                        }
                    },
                    actions = {
                        TextButton(
                            enabled = bitmap != null && !processing,
                            onClick = {
                                val src = bitmap ?: return@TextButton
                                scope.launch {
                                    processing = true
                                    try {
                                        val html = withContext(Dispatchers.IO) {
                                            val c = crop.clamp()
                                            ImageHtml.cropRotateAndSave(
                                                context, src, rotation,
                                                c.left, c.top, c.right, c.bottom
                                            )
                                        }
                                        src.recycle()
                                        bitmap = null
                                        onConfirm(html)
                                    } catch (e: Exception) {
                                        loadError = e.message
                                    } finally {
                                        processing = false
                                    }
                                }
                            }
                        ) { Text("完成") }
                    }
                )

                Text(
                    "拖动四角调整裁剪范围，可旋转纠正拍歪；只保留框内内容",
                    modifier = Modifier.padding(horizontal = 16.dp, vertical = 4.dp),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant
                )
                loadError?.let {
                    Text(it, color = MaterialTheme.colorScheme.error, modifier = Modifier.padding(horizontal = 16.dp))
                }

                Box(
                    Modifier
                        .weight(1f)
                        .fillMaxWidth()
                        .background(Color.Black.copy(alpha = 0.88f))
                        .onSizeChanged { containerSize = it },
                    contentAlignment = Alignment.Center
                ) {
                    val bmp = bitmap
                    if (bmp != null && containerSize.width > 0) {
                        Box(Modifier.graphicsLayer { rotationZ = rotation }) {
                            CropEditor(
                                bitmap = bmp,
                                crop = crop,
                                containerSize = containerSize,
                                onCropChange = { crop = it.clamp() }
                            )
                        }
                    } else if (loadError == null) {
                        CircularProgressIndicator(color = Color.White)
                    }
                }

                Row(
                    Modifier.fillMaxWidth().padding(12.dp),
                    horizontalArrangement = Arrangement.SpaceEvenly
                ) {
                    OutlinedButton(onClick = { rotation -= 90f }) {
                        Icon(Icons.Default.RotateLeft, null, Modifier.size(18.dp))
                        Spacer(Modifier.width(4.dp))
                        Text("左转")
                    }
                    OutlinedButton(onClick = { rotation += 90f }) {
                        Icon(Icons.Default.RotateRight, null, Modifier.size(18.dp))
                        Spacer(Modifier.width(4.dp))
                        Text("右转")
                    }
                    OutlinedButton(onClick = {
                        crop = NormalizedCropRect()
                        rotation = 0f
                    }) { Text("重置") }
                }
                if (processing) LinearProgressIndicator(Modifier.fillMaxWidth())
            }
        }
    }
}

@Composable
private fun CropEditor(
    bitmap: Bitmap,
    crop: NormalizedCropRect,
    containerSize: IntSize,
    onCropChange: (NormalizedCropRect) -> Unit
) {
    val imageBitmap = remember(bitmap) { bitmap.asImageBitmap() }
    val imageBounds = remember(containerSize, bitmap.width, bitmap.height) {
        computeImageBounds(containerSize, bitmap.width, bitmap.height)
    }

    fun toScreenRect(c: NormalizedCropRect): Rect {
        val w = imageBounds.width
        val h = imageBounds.height
        return Rect(
            imageBounds.left + c.left * w,
            imageBounds.top + c.top * h,
            imageBounds.left + c.right * w,
            imageBounds.top + c.bottom * h
        )
    }

    fun toNormalized(rect: Rect): NormalizedCropRect {
        val w = imageBounds.width.coerceAtLeast(1f)
        val h = imageBounds.height.coerceAtLeast(1f)
        return NormalizedCropRect(
            ((rect.left - imageBounds.left) / w).coerceIn(0f, 1f),
            ((rect.top - imageBounds.top) / h).coerceIn(0f, 1f),
            ((rect.right - imageBounds.left) / w).coerceIn(0f, 1f),
            ((rect.bottom - imageBounds.top) / h).coerceIn(0f, 1f)
        )
    }

    var activeHandle by remember { mutableStateOf(CropHandle.NONE) }
    val cropScreenRect = toScreenRect(crop)

    Box(
        Modifier
            .fillMaxSize()
            .pointerInput(crop, imageBounds) {
                detectDragGestures(
                    onDragStart = { activeHandle = hitTestHandle(it, cropScreenRect) },
                    onDragEnd = { activeHandle = CropHandle.NONE },
                    onDragCancel = { activeHandle = CropHandle.NONE },
                    onDrag = { change, dragAmount ->
                        change.consume()
                        val current = toScreenRect(crop)
                        val updated = when (activeHandle) {
                            CropHandle.MOVE -> {
                                val w = current.width
                                val h = current.height
                                var l = (current.left + dragAmount.x)
                                    .coerceIn(imageBounds.left, imageBounds.right - w)
                                var t = (current.top + dragAmount.y)
                                    .coerceIn(imageBounds.top, imageBounds.bottom - h)
                                Rect(l, t, l + w, t + h)
                            }
                            CropHandle.TOP_LEFT -> Rect(
                                (current.left + dragAmount.x).coerceIn(imageBounds.left, current.right - 40f),
                                (current.top + dragAmount.y).coerceIn(imageBounds.top, current.bottom - 40f),
                                current.right, current.bottom
                            )
                            CropHandle.TOP_RIGHT -> Rect(
                                current.left,
                                (current.top + dragAmount.y).coerceIn(imageBounds.top, current.bottom - 40f),
                                (current.right + dragAmount.x).coerceIn(current.left + 40f, imageBounds.right),
                                current.bottom
                            )
                            CropHandle.BOTTOM_LEFT -> Rect(
                                (current.left + dragAmount.x).coerceIn(imageBounds.left, current.right - 40f),
                                current.top, current.right,
                                (current.bottom + dragAmount.y).coerceIn(current.top + 40f, imageBounds.bottom)
                            )
                            CropHandle.BOTTOM_RIGHT -> Rect(
                                current.left, current.top,
                                (current.right + dragAmount.x).coerceIn(current.left + 40f, imageBounds.right),
                                (current.bottom + dragAmount.y).coerceIn(current.top + 40f, imageBounds.bottom)
                            )
                            else -> current
                        }
                        onCropChange(toNormalized(updated))
                    }
                )
            }
    ) {
        Canvas(Modifier.fillMaxSize()) {
            drawImage(
                image = imageBitmap,
                dstOffset = androidx.compose.ui.unit.IntOffset(imageBounds.left.toInt(), imageBounds.top.toInt()),
                dstSize = androidx.compose.ui.unit.IntSize(imageBounds.width.toInt(), imageBounds.height.toInt())
            )
            val scr = toScreenRect(crop)
            drawRect(Color.Black.copy(alpha = 0.5f), topLeft = Offset.Zero, size = Size(size.width, scr.top))
            drawRect(Color.Black.copy(alpha = 0.5f), topLeft = Offset(0f, scr.bottom), size = Size(size.width, size.height - scr.bottom))
            drawRect(Color.Black.copy(alpha = 0.5f), topLeft = Offset(0f, scr.top), size = Size(scr.left, scr.height))
            drawRect(Color.Black.copy(alpha = 0.5f), topLeft = Offset(scr.right, scr.top), size = Size(size.width - scr.right, scr.height))
            drawRect(Color.White, topLeft = scr.topLeft, size = scr.size, style = Stroke(2.dp.toPx()))
            listOf(
                Offset(scr.left, scr.top), Offset(scr.right, scr.top),
                Offset(scr.left, scr.bottom), Offset(scr.right, scr.bottom)
            ).forEach { c ->
                drawCircle(Color.White, 12.dp.toPx(), c)
                drawCircle(Color(0xFF1976D2), 8.dp.toPx(), c)
            }
        }
    }
}

private fun computeImageBounds(container: IntSize, bmpW: Int, bmpH: Int): Rect {
    val cw = container.width.toFloat()
    val ch = container.height.toFloat()
    if (cw <= 0f || ch <= 0f || bmpW <= 0 || bmpH <= 0) return Rect.Zero
    val scale = min(cw / bmpW, ch / bmpH) * 0.92f
    val dw = bmpW * scale
    val dh = bmpH * scale
    val left = (cw - dw) / 2f
    val top = (ch - dh) / 2f
    return Rect(left, top, left + dw, top + dh)
}

private fun hitTestHandle(point: Offset, rect: Rect): CropHandle {
    val pts = listOf(
        CropHandle.TOP_LEFT to Offset(rect.left, rect.top),
        CropHandle.TOP_RIGHT to Offset(rect.right, rect.top),
        CropHandle.BOTTOM_LEFT to Offset(rect.left, rect.bottom),
        CropHandle.BOTTOM_RIGHT to Offset(rect.right, rect.bottom)
    )
    pts.forEach { (h, p) -> if (hypot(point.x - p.x, point.y - p.y) < 48f) return h }
    return if (point.x in rect.left..rect.right && point.y in rect.top..rect.bottom) {
        CropHandle.MOVE
    } else CropHandle.NONE
}

private val Rect.size: Size get() = Size(width, height)
