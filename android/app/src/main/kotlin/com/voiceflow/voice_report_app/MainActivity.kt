package com.voiceflow.voice_report_app

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import java.nio.LongBuffer
import java.util.Random
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.ln
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt

class MainActivity : FlutterActivity() {
    private val channelName = "com.voiceflow.voice_report/asr"
    private val reqRecordAudio = 2001
    private val pickAudioReqCode = 9042

    private var audioRecord: AudioRecord? = null
    private var recordingThread: Thread? = null
    @Volatile private var isRecording = false
    private var pcmBuffer = ByteArrayOutputStream()
    private var pendingStartResult: MethodChannel.Result? = null
    private var pendingAudioPickResult: MethodChannel.Result? = null

    private val ortEnv: OrtEnvironment by lazy { OrtEnvironment.getEnvironment() }
    private val sessions = mutableMapOf<String, OrtSession>()
    private val vocabs = mutableMapOf<String, List<String>>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startRecording" -> handleStartRecording(result)
                    "stopRecording" -> handleStopRecording(result)
                    "pickAudioFile" -> handlePickAudioFile(result)
                    "transcribeWav" -> {
                        val wavPath = call.argument<String>("wavPath") ?: ""
                        val lang = (call.argument<String>("lang") ?: "ar").lowercase()
                        val modelsDir = call.argument<String>("modelsDir") ?: ""
                        Thread {
                            try {
                                val res = runOnnxTranscription(wavPath, lang, modelsDir)
                                runOnUiThread { result.success(res) }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("ASR_ERROR", e.message ?: "فشل التفريغ الصوتي", null)
                                }
                            }
                        }.start()
                    }
                    // ⚡ جديد: تحرير النماذج من الذاكرة
                    "releaseSessions" -> {
                        releaseSessions()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // ⚡ جديد: تحرير كل الجلسات من الرام
    private fun releaseSessions() {
        sessions.values.forEach { session ->
            try {
                session.close()
            } catch (_: Exception) {
            }
        }
        sessions.clear()
        vocabs.clear()
    }

    // ⚡ جديد: تحرير تلقائي عند إغلاق التطبيق
    override fun onDestroy() {
        releaseSessions()
        super.onDestroy()
    }

    private fun handlePickAudioFile(result: MethodChannel.Result) {
        if (pendingAudioPickResult != null) {
            result.error("ALREADY_PICKING", "نافذة اختيار الملفات مفتوحة بالفعل.", null)
            return
        }
        pendingAudioPickResult = result
        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
            type = "audio/*"
            addCategory(Intent.CATEGORY_OPENABLE)
        }
        startActivityForResult(
            Intent.createChooser(intent, "اختر ملفاً صوتياً"),
            pickAudioReqCode
        )
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == pickAudioReqCode) {
            val res = pendingAudioPickResult
            pendingAudioPickResult = null
            if (res == null) return

            val uri = data?.data
            if (resultCode == Activity.RESULT_OK && uri != null) {
                try {
                    val tempFile = File(cacheDir, "imported_audio_${System.currentTimeMillis()}.wav")
                    contentResolver.openInputStream(uri)?.use { input ->
                        tempFile.outputStream().use { output -> input.copyTo(output) }
                    }
                    res.success(tempFile.absolutePath)
                } catch (e: Exception) {
                    res.error("PICK_ERR", e.message ?: "تعذر قراءة الملف الصوتي", null)
                }
            } else {
                res.success(null)
            }
        }
    }

    private fun handleStartRecording(result: MethodChannel.Result) {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
            != PackageManager.PERMISSION_GRANTED
        ) {
            pendingStartResult = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.RECORD_AUDIO),
                reqRecordAudio
            )
            return
        }
        startAudioCapture(result)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == reqRecordAudio) {
            val res = pendingStartResult
            pendingStartResult = null
            if (res != null) {
                if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                    startAudioCapture(res)
                } else {
                    res.error("PERMISSION_DENIED", "تم رفض إذن الميكروفون.", null)
                }
            }
        }
    }

    private fun startAudioCapture(result: MethodChannel.Result) {
        if (isRecording) {
            result.success(null)
            return
        }

        val sampleRate = 16000
        val channelConfig = AudioFormat.CHANNEL_IN_MONO
        val audioFormat = AudioFormat.ENCODING_PCM_16BIT
        val minBuf = AudioRecord.getMinBufferSize(sampleRate, channelConfig, audioFormat)
        val bufferSize = maxOf(minBuf * 2, 4096)

        try {
            val recorder = AudioRecord(
                MediaRecorder.AudioSource.VOICE_RECOGNITION,
                sampleRate,
                channelConfig,
                audioFormat,
                bufferSize
            )
            if (recorder.state != AudioRecord.STATE_INITIALIZED) {
                result.error("MIC_INIT_FAILED", "تعذّر تهيئة الميكروفون.", null)
                return
            }

            pcmBuffer = ByteArrayOutputStream()
            isRecording = true
            audioRecord = recorder
            recorder.startRecording()

            recordingThread = Thread {
                val chunk = ByteArray(bufferSize)
                while (isRecording) {
                    val read = recorder.read(chunk, 0, chunk.size)
                    if (read > 0) {
                        synchronized(pcmBuffer) {
                            pcmBuffer.write(chunk, 0, read)
                        }
                    }
                }
            }.apply { start() }

            result.success(null)
        } catch (e: SecurityException) {
            result.error("PERMISSION_DENIED", e.message, null)
        } catch (e: Exception) {
            result.error("MIC_ERROR", e.message, null)
        }
    }

    private fun handleStopRecording(result: MethodChannel.Result) {
        if (!isRecording) {
            result.error("NOT_RECORDING", "لا يوجد تسجيل نشط حالياً.", null)
            return
        }

        isRecording = false
        try {
            audioRecord?.stop()
            recordingThread?.join(500)
            audioRecord?.release()
        } catch (_: Exception) {
        } finally {
            audioRecord = null
            recordingThread = null
        }

        val pcmData: ByteArray
        synchronized(pcmBuffer) {
            pcmData = pcmBuffer.toByteArray()
        }

        val outFile = File(cacheDir, "rec_${System.currentTimeMillis()}.wav")
        writeWavFile(outFile, pcmData, sampleRate = 16000, channels = 1, bitsPerSample = 16)
        result.success(outFile.absolutePath)
    }

    private fun writeWavFile(
        file: File,
        pcmData: ByteArray,
        sampleRate: Int,
        channels: Int,
        bitsPerSample: Int
    ) {
        val byteRate = sampleRate * channels * bitsPerSample / 8
        val blockAlign = (channels * bitsPerSample / 8).toShort()
        val totalDataLen = pcmData.size + 36

        val header = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        header.put("RIFF".toByteArray(Charsets.US_ASCII))
        header.putInt(totalDataLen)
        header.put("WAVE".toByteArray(Charsets.US_ASCII))
        header.put("fmt ".toByteArray(Charsets.US_ASCII))
        header.putInt(16)
        header.putShort(1)
        header.putShort(channels.toShort())
        header.putInt(sampleRate)
        header.putInt(byteRate)
        header.putShort(blockAlign)
        header.putShort(bitsPerSample.toShort())
        header.put("data".toByteArray(Charsets.US_ASCII))
        header.putInt(pcmData.size)

        FileOutputStream(file).use { fos ->
            fos.write(header.array())
            fos.write(pcmData)
        }
    }

    private fun getSessionAndVocab(lang: String, modelsDir: String): Pair<OrtSession, List<String>> {
        val existingSession = sessions[lang]
        val existingVocab = vocabs[lang]
        if (existingSession != null && existingVocab != null) {
            return Pair(existingSession, existingVocab)
        }

        val langDir = File(modelsDir, lang)
        val modelFile = File(langDir, "model_int8.onnx")
        val vocabFile = File(langDir, "vocab.json")

        if (!modelFile.exists() || !vocabFile.exists()) {
            throw IllegalStateException("ملفات النموذج غير موجودة في: ${langDir.absolutePath}")
        }

        val opts = OrtSession.SessionOptions().apply {
            setOptimizationLevel(OrtSession.SessionOptions.OptLevel.ALL_OPT)
        }
        val session = ortEnv.createSession(modelFile.absolutePath, opts)

        val arr = JSONArray(vocabFile.readText(Charsets.UTF_8))
        val vocabList = List(arr.length()) { idx -> arr.getString(idx) }

        sessions[lang] = session
        vocabs[lang] = vocabList
        return Pair(session, vocabList)
    }

    private fun cleanTranscript(raw: String, lang: String): String {
        var text = raw.replace("▁", " ")
            .replace(Regex("\\s+"), " ")
            .replace(Regex("\\s+([،؛؟.,!?])"), "$1")
            .trim()

        if (lang == "ar") {
            text = text.replace(Regex("[\\u064B-\\u065F\\u0670]"), "")
                .replace(Regex("(.)\\1{2,}"), "$1$1")
        }
        return text.trim()
    }

    private fun runOnnxTranscription(
        wavPath: String,
        lang: String,
        modelsDir: String
    ): Map<String, Any> {
        val t0 = System.nanoTime()
        val wavFile = File(wavPath)
        if (!wavFile.exists()) {
            throw IllegalArgumentException("ملف الصوت غير موجود: $wavPath")
        }

        val rawBytes = wavFile.readBytes()
        if (rawBytes.size <= 44) {
            throw IllegalArgumentException("ملف الصوت قصير جداً أو فارغ.")
        }

        val headerBuf = ByteBuffer.wrap(rawBytes, 0, 44).order(ByteOrder.LITTLE_ENDIAN)
        val channels = headerBuf.getShort(22).toInt()
        val sampleRate = headerBuf.getInt(24)
        val bitsPerSample = headerBuf.getShort(34).toInt()

        val pcmOffset = 44
        val numSamples = (rawBytes.size - pcmOffset) / (bitsPerSample / 8)
        val pcmBuf = ByteBuffer.wrap(rawBytes, pcmOffset, rawBytes.size - pcmOffset)
            .order(ByteOrder.LITTLE_ENDIAN)

        var mono = FloatArray(numSamples / max(1, channels))
        if (bitsPerSample == 16) {
            for (i in mono.indices) {
                var sum = 0f
                for (c in 0 until channels) {
                    sum += pcmBuf.short.toFloat() / 32768.0f
                }
                mono[i] = sum / channels
            }
        } else {
            throw IllegalArgumentException("صيغة WAV المدعومة هي 16-bit PCM.")
        }

        if (sampleRate != 16000) {
            val newLen = (mono.size.toLong() * 16000L / sampleRate).toInt()
            val resampled = FloatArray(newLen)
            for (i in 0 until newLen) {
                val srcPos = i.toFloat() * sampleRate / 16000f
                val idx0 = srcPos.toInt().coerceIn(0, mono.size - 1)
                val idx1 = (idx0 + 1).coerceIn(0, mono.size - 1)
                val frac = srcPos - idx0
                resampled[i] = mono[idx0] * (1f - frac) + mono[idx1] * frac
            }
            mono = resampled
        }

        val durationSec = mono.size / 16000.0
        val (logMel, numFrames) = computeLogMel(mono, normalizeCmvn = (lang == "ar"))
        val (session, vocab) = getSessionAndVocab(lang, modelsDir)

        val flatFeatures = FloatArray(80 * numFrames)
        for (m in 0 until 80) {
            System.arraycopy(logMel[m], 0, flatFeatures, m * numFrames, numFrames)
        }

        val inputNames = session.inputNames.toList()
        val featTensor = OnnxTensor.createTensor(
            ortEnv,
            FloatBuffer.wrap(flatFeatures),
            longArrayOf(1L, 80L, numFrames.toLong())
        )
        val inputs = mutableMapOf<String, OnnxTensor>(inputNames[0] to featTensor)
        var lenTensor: OnnxTensor? = null
        if (inputNames.size > 1) {
            lenTensor = OnnxTensor.createTensor(
                ortEnv,
                LongBuffer.wrap(longArrayOf(numFrames.toLong())),
                longArrayOf(1L)
            )
            inputs[inputNames[1]] = lenTensor
        }

        val textResult: String
        try {
            session.run(inputs).use { outputs ->
                @Suppress("UNCHECKED_CAST")
                val logits = outputs[0].value as Array<Array<FloatArray>>
                val timeSteps = logits[0]
                val blankId = vocab.size
                val sb = StringBuilder()
                var prevId = -1

                for (t in timeSteps.indices) {
                    val row = timeSteps[t]
                    var bestId = 0
                    var bestVal = row[0]
                    for (k in 1 until row.size) {
                        if (row[k] > bestVal) {
                            bestVal = row[k]
                            bestId = k
                        }
                    }
                    if (bestId != prevId && bestId != blankId && bestId < vocab.size) {
                        sb.append(vocab[bestId])
                    }
                    prevId = bestId
                }
                textResult = cleanTranscript(sb.toString(), lang)
            }
        } finally {
            featTensor.close()
            lenTensor?.close()
        }

        val elapsedSec = (System.nanoTime() - t0) / 1_000_000_000.0
        return mapOf(
            "text" to if (textResult.isEmpty()) "(لم يتم التقاط كلام واضح)" else textResult,
            "duration" to (Math.round(durationSec * 100.0) / 100.0),
            "elapsed" to (Math.round(elapsedSec * 1000.0) / 1000.0)
        )
    }

    private fun computeLogMel(
        rawAudio: FloatArray,
        normalizeCmvn: Boolean
    ): Pair<Array<FloatArray>, Int> {
        val paddedAudio = if (rawAudio.size < 400) {
            FloatArray(400).also { System.arraycopy(rawAudio, 0, it, 0, rawAudio.size) }
        } else {
            rawAudio
        }

        val rng = Random(42L)
        val dithered = FloatArray(paddedAudio.size) { i ->
            paddedAudio[i] + (rng.nextGaussian().toFloat() * 1e-5f)
        }

        val preEmph = FloatArray(dithered.size)
        preEmph[0] = dithered[0]
        for (i in 1 until dithered.size) {
            preEmph[i] = dithered[i] - 0.97f * dithered[i - 1]
        }

        val nFft = 512
        val winLength = 400
        val hopLength = 160
        val pad = nFft / 2

        val reflected = FloatArray(preEmph.size + 2 * pad)
        for (i in 0 until pad) {
            reflected[pad - 1 - i] = preEmph[min(i + 1, preEmph.size - 1)]
        }
        System.arraycopy(preEmph, 0, reflected, pad, preEmph.size)
        for (i in 0 until pad) {
            reflected[pad + preEmph.size + i] = preEmph[max(0, preEmph.size - 2 - i)]
        }

        val numFrames = 1 + (reflected.size - nFft) / hopLength
        val window = FloatArray(nFft)
        val winStart = (nFft - winLength) / 2
        for (n in 0 until winLength) {
            window[winStart + n] = (0.5 - 0.5 * cos(2.0 * PI * n / (winLength - 1))).toFloat()
        }

        val nFreqs = nFft / 2 + 1
        val powerSpec = Array(nFreqs) { FloatArray(numFrames) }
        val real = FloatArray(nFft)
        val imag = FloatArray(nFft)

        for (t in 0 until numFrames) {
            val offset = t * hopLength
            for (n in 0 until nFft) {
                real[n] = reflected[offset + n] * window[n]
                imag[n] = 0f
            }
            fftInPlace(real, imag)
            for (k in 0 until nFreqs) {
                powerSpec[k][t] = real[k] * real[k] + imag[k] * imag[k]
            }
        }

        val fb = buildMelFilterbank(nFft = nFft, sampleRate = 16000, nMels = 80)
        val logMel = Array(80) { FloatArray(numFrames) }

        for (m in 0 until 80) {
            val weights = fb[m]
            for (t in 0 until numFrames) {
                var energy = 0f
                for (k in 0 until nFreqs) {
                    val w = weights[k]
                    if (w != 0f) energy += w * powerSpec[k][t]
                }
                logMel[m][t] = ln(energy + 1e-5f)
            }
            if (normalizeCmvn) {
                var sum = 0.0
                for (t in 0 until numFrames) sum += logMel[m][t]
                val mean = (sum / numFrames).toFloat()
                var sqSum = 0.0
                for (t in 0 until numFrames) {
                    val d = logMel[m][t] - mean
                    sqSum += d * d
                }
                val std = sqrt((sqSum / numFrames).toFloat()) + 1e-5f
                for (t in 0 until numFrames) {
                    logMel[m][t] = (logMel[m][t] - mean) / std
                }
            }
        }

        return Pair(logMel, numFrames)
    }

    private fun buildMelFilterbank(nFft: Int, sampleRate: Int, nMels: Int): Array<FloatArray> {
        val nFreqs = nFft / 2 + 1
        val melMin = 0.0
        val melMax = 2595.0 * log10(1.0 + (sampleRate / 2.0) / 700.0)
        val bins = IntArray(nMels + 2) { i ->
            val mel = melMin + (melMax - melMin) * i / (nMels + 1)
            val hz = 700.0 * (10.0.pow(mel / 2595.0) - 1.0)
            floor((nFft + 1) * hz / sampleRate).toInt().coerceIn(0, nFreqs - 1)
        }

        val fb = Array(nMels) { FloatArray(nFreqs) }
        for (m in 1..nMels) {
            val fl = bins[m - 1]
            val fc = bins[m]
            val fr = bins[m + 1]
            if (fc > fl) {
                for (k in fl until fc) {
                    fb[m - 1][k] = (k - fl).toFloat() / (fc - fl)
                }
            }
            if (fr > fc) {
                for (k in fc until fr) {
                    fb[m - 1][k] = (fr - k).toFloat() / (fr - fc)
                }
            }
        }
        return fb
    }

    private fun fftInPlace(real: FloatArray, imag: FloatArray) {
        val n = real.size
        var j = 0
        for (i in 1 until n) {
            var bit = n shr 1
            while (j and bit != 0) {
                j = j xor bit
                bit = bit shr 1
            }
            j = j xor bit
            if (i < j) {
                val tr = real[i]; real[i] = real[j]; real[j] = tr
                val ti = imag[i]; imag[i] = imag[j]; imag[j] = ti
            }
        }
        var len = 2
        while (len <= n) {
            val half = len shr 1
            val ang = -2.0 * PI / len
            val wStepR = cos(ang).toFloat()
            val wStepI = sin(ang).toFloat()
            var i = 0
            while (i < n) {
                var wR = 1f
                var wI = 0f
                for (k in 0 until half) {
                    val uR = real[i + k]
                    val uI = imag[i + k]
                    val vR = real[i + k + half] * wR - imag[i + k + half] * wI
                    val vI = real[i + k + half] * wI + imag[i + k + half] * wR
                    real[i + k] = uR + vR
                    imag[i + k] = uI + vI
                    real[i + k + half] = uR - vR
                    imag[i + k + half] = uI - vI
                    val nextWR = wR * wStepR - wI * wStepI
                    wI = wR * wStepI + wI * wStepR
                    wR = nextWR
                }
                i += len
            }
            len = len shl 1
        }
    }
}