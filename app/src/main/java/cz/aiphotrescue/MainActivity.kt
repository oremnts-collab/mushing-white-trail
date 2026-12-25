package cz.aiphotrescue

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.label.ImageLabeling
import com.google.mlkit.vision.label.defaults.ImageLabelerOptions
import java.util.concurrent.TimeUnit
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlin.math.pow

private enum class PhotoGroup(val title: String, val color: Color) {
    GOOD("Ostré", Color(0xFF42D392)),
    RESCUE("Prověřit / zachránit", Color(0xFFFFC45C)),
    BLURRY("Neostré", Color(0xFFFF6B6B)),
    ERROR("Nelze načíst", Color(0xFF9AA4B2))
}
private data class PhotoResult(val uri: Uri, val name: String, val score: Double, val group: PhotoGroup, val aiLabels: List<String> = emptyList())

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { PhotoRescueApp() }
    }
}

@Composable
private fun PhotoRescueApp() {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var photos by remember { mutableStateOf<List<PhotoResult>>(emptyList()) }
    var busy by remember { mutableStateOf(false) }
    var progress by remember { mutableIntStateOf(0) }
    var total by remember { mutableIntStateOf(0) }
    var status by remember { mutableStateOf("Vyber fotografie. AI je analyzuje přímo v telefonu.") }\n    val labeler = remember { ImageLabeling.getClient(ImageLabelerOptions.Builder().setConfidenceThreshold(0.55f).build()) }

    val picker = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.GetMultipleContents()
    ) { uris ->
        if (uris.isNotEmpty()) {
            busy = true
            photos = emptyList()
            progress = 0
            total = uris.size
            status = "AI lokálně rozpoznává obsah a kontroluje ostrost ${uris.size} fotografií…"
            scope.launch {
                val results = mutableListOf<PhotoResult>()
                uris.forEachIndexed { index, uri ->
                    val result = withContext(Dispatchers.IO) {
                        runCatching {
                            val name = uri.lastPathSegment?.substringAfterLast('/') ?: "Fotografie ${index + 1}"
                            val options = BitmapFactory.Options().apply { inSampleSize = 4 }
                            val bitmap = context.contentResolver.openInputStream(uri)?.use {
                                BitmapFactory.decodeStream(it, null, options)
                            }
                            if (bitmap == null) PhotoResult(uri, name, 0.0, PhotoGroup.ERROR)
                            else {
                                val score = sharpnessScore(bitmap)
                                val labels = runCatching {
                                    Tasks.await(labeler.process(InputImage.fromBitmap(bitmap, 0)), 15, TimeUnit.SECONDS)
                                        .sortedByDescending { it.confidence }
                                        .take(4)
                                        .map { translateLabel(it.text) }
                                }.getOrDefault(emptyList())
                                bitmap.recycle()
                                val group = when {
                                    score < 45.0 -> PhotoGroup.BLURRY
                                    score < 180.0 -> PhotoGroup.RESCUE
                                    else -> PhotoGroup.GOOD
                                }
                                PhotoResult(uri, name, score, group, labels)
                            }
                        }.getOrElse { PhotoResult(uri, "Fotografie ${index + 1}", 0.0, PhotoGroup.ERROR) }
                    }
                    results += result
                    photos = results.toList()
                    progress = index + 1
                }
                busy = false
                status = "Hotovo. Výsledky jsou orientační, originály zůstaly nedotčené."
            }
        }
    }

    val good = photos.count { it.group == PhotoGroup.GOOD }
    val rescue = photos.count { it.group == PhotoGroup.RESCUE }
    val blurry = photos.count { it.group == PhotoGroup.BLURRY }

    MaterialTheme(colorScheme = darkColorScheme(
        primary = Color(0xFFB7F36B), background = Color(0xFF0B0D10),
        surface = Color(0xFF15191F), onBackground = Color(0xFFF2F4F7),
        onSurface = Color(0xFFF2F4F7)
    )) {
        Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
            Column(
                Modifier.fillMaxSize().padding(horizontal = 18.dp, vertical = 22.dp),
                verticalArrangement = Arrangement.spacedBy(16.dp)
            ) {
                Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                    Text("AI PHOTO RESCUE", color = Color(0xFFB7F36B), fontSize = 12.sp, fontWeight = FontWeight.Bold, letterSpacing = 2.sp)
                    Text("Zachraň každý dobrý záběr.", fontSize = 27.sp, fontWeight = FontWeight.Bold)
                    Text("AI rozpoznávání obsahu • vše běží v telefonu", color = Color(0xFF9AA4B2), fontSize = 13.sp)
                }
                Card(colors = CardDefaults.cardColors(containerColor = Color(0xFF15191F)), shape = RoundedCornerShape(22.dp)) {
                    Column(Modifier.fillMaxWidth().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                        Text("PRVNÍ KROK", color = Color(0xFF9AA4B2), fontSize = 11.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.5.sp)
                        Text("Vyber fotografie (i stovky najednou)", fontSize = 19.sp, fontWeight = FontWeight.SemiBold)
                        Text("AI rozpozná obsah snímku (např. psa, člověka či přírodu) a změří ostrost. Originály zůstávají nedotčené.", color = Color(0xFFB6BEC9), fontSize = 13.sp)
                        Button(
                            onClick = {
                                status = "Otevírám výběr fotografií…"
                                runCatching { picker.launch("image/*") }
                                    .onFailure { error ->
                                        status = "Výběr se nepodařilo otevřít: ${error.message ?: "neznámá chyba"}"
                                    }
                            },
                            enabled = !busy, modifier = Modifier.fillMaxWidth().height(52.dp),
                            shape = RoundedCornerShape(14.dp)
                        ) { Text("＋  Vybrat fotografie", fontWeight = FontWeight.Bold) }
                        if (busy) {
                            LinearProgressIndicator(progress = { if (total == 0) 0f else progress.toFloat() / total }, modifier = Modifier.fillMaxWidth())
                            Text("Zpracováno: $progress / $total", color = Color(0xFFB6BEC9), fontSize = 12.sp)
                        }
                    }
                }
                if (photos.isNotEmpty()) {
                    Row(horizontalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
                        SummaryTile("OSTRÉ", good, PhotoGroup.GOOD.color, Modifier.weight(1f))
                        SummaryTile("ZÁCHRANA", rescue, PhotoGroup.RESCUE.color, Modifier.weight(1f))
                        SummaryTile("NEOSTRÉ", blurry, PhotoGroup.BLURRY.color, Modifier.weight(1f))
                    }
                }
                Text(status, color = Color(0xFF9AA4B2), fontSize = 12.sp)
                if (photos.isNotEmpty()) {
                    Text("VÝSLEDKY ANALÝZY", color = Color(0xFF9AA4B2), fontSize = 11.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.5.sp)
                    LazyColumn(verticalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.weight(1f)) {
                        items(photos, key = { it.uri.toString() }) { item ->
                            Row(
                                Modifier.fillMaxWidth().background(Color(0xFF15191F), RoundedCornerShape(13.dp)).padding(12.dp),
                                verticalAlignment = Alignment.CenterVertically
                            ) {
                                Box(Modifier.size(9.dp).background(item.group.color, CircleShape))
                                Spacer(Modifier.width(10.dp))
                                Column(Modifier.weight(1f)) {
                                    Text(item.name, fontSize = 13.sp, fontWeight = FontWeight.Medium, maxLines = 1)
                                    Text(item.group.title, color = item.group.color, fontSize = 11.sp)
                                    if (item.aiLabels.isNotEmpty()) {
                                        Text("AI: ${item.aiLabels.joinToString(" • ")}", color = Color(0xFFB7F36B), fontSize = 10.sp, maxLines = 1)
                                    }
                                }
                                Text(if (item.group == PhotoGroup.ERROR) "—" else item.score.toInt().toString(), color = Color(0xFFB6BEC9), fontSize = 12.sp)
                            }
                        }
                    }
                } else {
                    Spacer(Modifier.weight(1f))
                    Text("DALŠÍ NA ŘADĚ", color = Color(0xFF9AA4B2), fontSize = 11.sp, fontWeight = FontWeight.Bold, letterSpacing = 1.5.sp)
                    Text("AI odšumění • odstranění pohybové neostrosti • dávkový export ve vysoké kvalitě", color = Color(0xFFB6BEC9), fontSize = 13.sp, lineHeight = 20.sp)
                }
                Text("VERZE 0.2.0 • LOKÁLNÍ AI ROZPOZNÁVÁNÍ", color = Color(0xFF606B78), fontSize = 10.sp, letterSpacing = 1.sp)
            }
        }
    }
}

@Composable
private fun SummaryTile(label: String, count: Int, tint: Color, modifier: Modifier) {
    Column(modifier.background(Color(0xFF15191F), RoundedCornerShape(14.dp)).padding(12.dp)) {
        Text(count.toString(), color = tint, fontSize = 22.sp, fontWeight = FontWeight.Bold)
        Text(label, color = Color(0xFF9AA4B2), fontSize = 9.sp, fontWeight = FontWeight.Bold, letterSpacing = 0.5.sp)
    }
}

private fun sharpnessScore(bitmap: Bitmap): Double {
    val width = bitmap.width
    val height = bitmap.height
    if (width < 3 || height < 3) return 0.0
    val pixels = IntArray(width * height)
    bitmap.getPixels(pixels, 0, width, 0, 0, width, height)
    fun gray(c: Int): Double {
        val r = (c shr 16) and 255
        val g = (c shr 8) and 255
        val b = c and 255
        return 0.299 * r + 0.587 * g + 0.114 * b
    }
    val values = DoubleArray(pixels.size) { gray(pixels[it]) }
    var sum = 0.0
    var sumSq = 0.0
    var count = 0
    for (y in 1 until height - 1 step 2) {
        for (x in 1 until width - 1 step 2) {
            val i = y * width + x
            val lap = values[i - width] + values[i - 1] + values[i + 1] + values[i + width] - 4.0 * values[i]
            sum += lap
            sumSq += lap.pow(2)
            count++
        }
    }
    if (count == 0) return 0.0
    val mean = sum / count
    return (sumSq / count - mean * mean).coerceAtLeast(0.0)
}

 
private fun translateLabel(label: String): String = when (label.lowercase()) {
    "dog" -> "Pes"
    "animal" -> "Zvíře"
    "mammal" -> "Savec"
    "pet" -> "Mazlíček"
    "person" -> "Člověk"
    "outdoor" -> "Exteriér"
    "nature" -> "Příroda"
    "snow" -> "Sníh"
    "water" -> "Voda"
    "sky" -> "Obloha"
    "vehicle" -> "Vozidlo"
    "sports" -> "Sport"
    "plant" -> "Rostlina"
    "tree" -> "Strom"
    "mountain" -> "Hory"
    "grass" -> "Tráva"
    "forest" -> "Les"
    "food" -> "Jídlo"
    "building" -> "Budova"
    else -> label.replaceFirstChar { it.uppercase() }
}
