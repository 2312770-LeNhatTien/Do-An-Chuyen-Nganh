package com.dlu.dacn.app_tam

import android.graphics.Bitmap
import android.graphics.Matrix
import android.media.MediaMetadataRetriever
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    // Lấy khung hình từ video để đếm offline trên điện thoại.
    // Dùng MediaMetadataRetriever có sẵn của Android nên không cần thêm thư viện.
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dem_cay/video")
            .setMethodCallHandler { call, result ->
                if (call.method != "layKhung") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val duongDan = call.argument<String>("duong_dan")!!
                val khungMoiGiay = call.argument<Int>("khung_moi_giay") ?: 3
                val toiDa = call.argument<Int>("toi_da") ?: 90
                val canh = call.argument<Int>("canh") ?: 960
                // chạy ở luồng riêng để không đứng giao diện
                thread {
                    try {
                        val ds = layKhung(duongDan, khungMoiGiay, toiDa, canh)
                        runOnUiThread { result.success(ds) }
                    } catch (e: Exception) {
                        runOnUiThread { result.error("video", e.message, null) }
                    }
                }
            }
    }

    /** Lấy khung hình cách đều nhau (mỗi giây vài khung, tối đa [toiDa] khung), trả về ảnh JPEG. */
    private fun layKhung(duongDan: String, khungMoiGiay: Int, toiDa: Int, canh: Int): List<ByteArray> {
        val r = MediaMetadataRetriever()
        try {
            r.setDataSource(duongDan)
            val dai = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLong() ?: 0L
            val xoay = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toInt() ?: 0
            val rongGoc = r.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toInt() ?: 0
            val soKhung = (dai * khungMoiGiay / 1000).toInt().coerceIn(1, toiDa)
            val ds = mutableListOf<ByteArray>()
            for (i in 0 until soKhung) {
                val ms = dai * i / soKhung
                val bm = r.getFrameAtTime(ms * 1000, MediaMetadataRetriever.OPTION_CLOSEST) ?: continue
                ds.add(nenJpeg(xoayNeuCan(thuNho(bm, canh), xoay, rongGoc, bm.width)))
            }
            return ds
        } finally {
            r.release()
        }
    }

    private fun thuNho(bm: Bitmap, canh: Int): Bitmap {
        val tl = canh.toFloat() / maxOf(bm.width, bm.height)
        if (tl >= 1f) return bm
        return Bitmap.createScaledBitmap(bm, (bm.width * tl).toInt(), (bm.height * tl).toInt(), true)
    }

    /** Video quay dọc: có máy trả khung chưa xoay, có máy đã xoay sẵn. */
    private fun xoayNeuCan(bm: Bitmap, xoay: Int, rongGoc: Int, rongKhung: Int): Bitmap {
        if (xoay == 0 || rongKhung != rongGoc) return bm
        val m = Matrix().apply { postRotate(xoay.toFloat()) }
        return Bitmap.createBitmap(bm, 0, 0, bm.width, bm.height, m, true)
    }

    private fun nenJpeg(bm: Bitmap): ByteArray {
        val s = ByteArrayOutputStream()
        bm.compress(Bitmap.CompressFormat.JPEG, 90, s)
        return s.toByteArray()
    }
}
