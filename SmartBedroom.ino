#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <WebServer.h>
#include <WiFiUdp.h>
#include <DNSServer.h>
#include <HTTPUpdateServer.h>
#include <Update.h>
#include <ArduinoOTA.h>
#include <Preferences.h>
#include <DHT.h>
#include <esp_task_wdt.h>
#include <esp_system.h>
#include <time.h>
#include <math.h>

// Kredensial WiFi Default (dipakai jika belum pernah memilih WiFi di portal)
const char* DEFAULT_WIFI_SSID     = "HIFI 4G";
const char* DEFAULT_WIFI_PASSWORD = "11223344";

// Fallback AP Portal Pemilihan WiFi
const char* AP_SSID     = "SmartSleep-ESP32";
const char* AP_PASSWORD = "12345678";

// URL Web App Google Apps Script default (bisa juga diisi langsung lewat Web ESP32 /gsheet)
const char* DEFAULT_GSHEET_URL = "https://script.google.com/macros/s/AKfycbx6n6UBvv8P5pTA_w7OewxfdDbpykV0AgpoycvCUfU0TJiHK37HSSLdcCaeJI8r4PmoBQ/exec";

// URL Backend Rust Cloud default (opsional; bisa diisi lewat Web ESP32 /cloud)
const char* DEFAULT_CLOUD_URL = "https://smartbedroom-backend-production.up.railway.app";
const char* DEFAULT_CLOUD_KEY = "";

// Pin Aktuator
#define RELAY_PIN  25  // Relay Kipas (Channel 1)
#define LAMP_PIN   26  // LED + Resistor ke GND (Active HIGH)
#define BUZZER_PIN 27  // Buzzer ke GND

// Pin 4 Sensor
#define DHTPIN          4
#define DHTTYPE         DHT22
#define PIR_PIN         13
#define MQ135_PIN       34
#define FC04_SOUND_PIN  35

#define MQ135_PREHEAT_MS        120000UL
#define PIR_WARMUP_MS           45000UL
#define PIR_DEBOUNCE_MS         250UL
#define PIR_COOLDOWN_MS         4000UL
#define PIR_WINDOW_MS           60000UL
#define GAS_AUTO_DELAY_MS       120000UL
#define FC04_SAMPLE_WINDOW_MS   3000UL
#define FC04_PULSE_DEBOUNCE_US  8000UL
#define WDT_TIMEOUT_MS          35000U

SET_LOOP_TASK_STACK_SIZE(16384);
#define WIFI_RETRY_INTERVAL_MS  15000UL
#define GSHEET_LOG_INTERVAL_MS  60000UL
#define GSHEET_FIRST_LOG_MS     10000UL
#define CLOUD_SYNC_INTERVAL_MS  3500UL

// Ambang Peringatan Tanda Bahaya (kondisi SANGAT tidak normal)
#define DANGER_TEMP_HIGH_C      35.0f
#define DANGER_TEMP_LOW_C       12.0f
#define DANGER_TEMP_HYST_C      1.5f
#define DANGER_GAS_RAW          1500
#define DANGER_GAS_CLEAR_RAW    1250
#define DANGER_HOLD_MS          2000UL
#define DANGER_MUTE_MS          60000UL

const float MQ135_RL_KOHM  = 10.0f;
const float MQ135_R0_CLEAN = 76.63f;
const float MQ135_PARAM_A  = 110.47f;
const float MQ135_PARAM_B  = -2.862f;

DHT dht(DHTPIN, DHTTYPE);
WebServer server(80);
DNSServer dnsServer;
HTTPUpdateServer httpUpdater;
Preferences prefs;
WiFiUDP discoveryUdp;
const uint16_t DISCOVERY_UDP_PORT = 4210;

// Konfigurasi WiFi tersimpan di NVS
String savedSsid = "";
String savedPass = "";
bool pendingWifiSwitch = false;
unsigned long pendingWifiSwitchAtMs = 0;

// Status Relay, LED & Buzzer
bool relayActiveLow = true;
bool relayState = false;
bool autoMode = false;
int relayRawLevel = HIGH;
bool lampState = false;
bool blinkMode = false;
bool buzzerContinuous = false;
bool buzzerBeepMode = false;
unsigned long lastBlinkMs = 0;
unsigned long testBurstEndMs = 0;
int activeFreq = 0;

// Peringatan Tanda Bahaya (Asap/Gas pekat atau Suhu ekstrem)
bool dangerActive = false;
String dangerReason = "";
unsigned long dangerSinceMs = 0;
unsigned long dangerMuteUntilMs = 0;

// Jam Internal & Alarm Bangun (sinkron via NTP WIB atau aplikasi Flutter)
bool alarmEnabled = false;
int alarmHour = 6;
int alarmMinute = 0;
bool alarmRinging = false;
bool clockSynced = false;
bool ntpStarted = false;
unsigned long clockBaseSec = 0;
unsigned long clockSyncMillis = 0;
int lastAlarmTriggeredDayMin = -1;

// Stabilitas WiFi & Diagnostik Reset
unsigned long lastWifiCheckMs = 0;
bool apFallbackActive = false;
String resetReasonStr = "UNKNOWN";

// Auto Logger Google Sheets
String gsheetUrl = "";
bool gsheetLastOk = false;
int gsheetLastCode = 0;
unsigned long gsheetSentCount = 0;
unsigned long lastGsheetAttemptMs = 0;
bool gsheetFirstSent = false;
String gsheetLastStatus = "Belum diatur";
bool pendingGsheetTest = false;

// Backend Cloud Rust (opsional untuk monitoring + kontrol online 24 jam)
String cloudUrl = "";
String cloudKey = "";
unsigned long lastCloudSyncMs = 0;
String cloudLastStatus = "Nonaktif (buka /cloud)";

void applyRelay(bool turnOn) {
  relayState = turnOn;
  relayRawLevel = relayActiveLow ? (turnOn ? LOW : HIGH) : (turnOn ? HIGH : LOW);
  digitalWrite(RELAY_PIN, relayRawLevel);
}

// Data 4 Sensor
float currentTemp = 0.0f;
float currentHumid = 0.0f;
bool dhtOk = false;
unsigned long lastDhtReadMs = 0;

int pirRawPin = LOW;
bool pirWarmedUp = false;
unsigned long pirHighSinceMs = 0;
unsigned long lastPirTriggerMs = 0;
bool pirStableTriggered = false;
unsigned long pirTriggerCount = 0;
unsigned long pirWindowStartMs = 0;
unsigned long pirWindowCount = 0;
unsigned long currentMotionPerMin = 0;

volatile unsigned long fc04IsrPulseCount = 0;
volatile unsigned long fc04LastIsrUs = 0;
int fc04IdleState = HIGH;
int fc04RawPin = HIGH;
unsigned long fc04WindowStartMs = 0;
unsigned long fc04WindowActivity = 0;
unsigned long lastSoundUpdateMs = 0;
float fc04SmoothedRaw = 150.0f;
int currentSoundRaw = 150;
float currentSoundDBA = 26.0f;

int currentGasRaw = 0;
float currentGasVolt = 0.0f;
float currentGasPPM = 10.0f;
bool mqWarmedUp = false;
unsigned long gasHighSinceMs = 0;

void IRAM_ATTR onSoundPulse() {
  unsigned long nowUs = micros();
  if (nowUs - fc04LastIsrUs >= FC04_PULSE_DEBOUNCE_US) {
    fc04IsrPulseCount++;
    fc04LastIsrUs = nowUs;
  }
}

String escapeJson(const String& s) {
  String out;
  out.reserve(s.length() + 4);
  for (size_t i = 0; i < s.length(); i++) {
    char c = s[i];
    if (c == '\\') out += "\\\\";
    else if (c == '\"') out += "\\\"";
    else if ((uint8_t)c >= 0x20) out += c;
  }
  return out;
}

String urlEncode(const String& s) {
  const char* hex = "0123456789ABCDEF";
  String out;
  out.reserve(s.length() * 2);
  for (size_t i = 0; i < s.length(); i++) {
    unsigned char c = (unsigned char)s[i];
    if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
        (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.' || c == '~') {
      out += (char)c;
    } else if (c == ' ') {
      out += "%20";
    } else {
      out += '%';
      out += hex[(c >> 4) & 0x0F];
      out += hex[c & 0x0F];
    }
  }
  return out;
}

const char* resetReasonToString(esp_reset_reason_t reason) {
  switch (reason) {
    case ESP_RST_POWERON:  return "POWERON";
    case ESP_RST_SW:       return "SW_RESET";
    case ESP_RST_PANIC:    return "PANIC";
    case ESP_RST_INT_WDT:  return "INT_WDT";
    case ESP_RST_TASK_WDT: return "TASK_WDT";
    case ESP_RST_WDT:      return "WDT";
    case ESP_RST_BROWNOUT: return "BROWNOUT";
    default:               return "OTHER";
  }
}

void setBuzzer(int freq) {
  if (freq <= 0) {
    if (activeFreq != 0) {
      noTone(BUZZER_PIN);
      digitalWrite(BUZZER_PIN, LOW);
      activeFreq = 0;
    }
    return;
  }
  if (activeFreq != freq) {
    tone(BUZZER_PIN, freq);
    activeFreq = freq;
  }
}

void startNtpIfConnected() {
  if (!ntpStarted && WiFi.status() == WL_CONNECTED) {
    configTime(7L * 3600L, 0, "pool.ntp.org", "time.google.com", "id.pool.ntp.org");
    ntpStarted = true;
  }
}

bool getDateTimeStrings(String& dateOut, String& timeOut, int& hourOut, int& minOut) {
  struct tm ti;
  if (getLocalTime(&ti, 5) && (ti.tm_year + 1900) >= 2024) {
    char dBuf[16];
    char tBuf[16];
    snprintf(dBuf, sizeof(dBuf), "%04d-%02d-%02d", ti.tm_year + 1900, ti.tm_mon + 1, ti.tm_mday);
    snprintf(tBuf, sizeof(tBuf), "%02d:%02d:%02d", ti.tm_hour, ti.tm_min, ti.tm_sec);
    dateOut = String(dBuf);
    timeOut = String(tBuf);
    hourOut = ti.tm_hour;
    minOut = ti.tm_min;
    clockSynced = true;
    return true;
  }

  if (clockSynced) {
    unsigned long elapsedSec = (millis() - clockSyncMillis) / 1000UL;
    unsigned long secOfDay = (clockBaseSec + elapsedSec) % 86400UL;
    hourOut = (int)(secOfDay / 3600UL);
    minOut = (int)((secOfDay % 3600UL) / 60UL);
    int sec = (int)(secOfDay % 60UL);
    char tBuf[16];
    snprintf(tBuf, sizeof(tBuf), "%02d:%02d:%02d", hourOut, minOut, sec);
    dateOut = "";
    timeOut = String(tBuf);
    return true;
  }

  dateOut = "";
  timeOut = "";
  hourOut = 0;
  minOut = 0;
  return false;
}

void setEspClock(int h, int m, int s) {
  h = constrain(h, 0, 23);
  m = constrain(m, 0, 59);
  s = constrain(s, 0, 59);
  clockBaseSec = (unsigned long)h * 3600UL + (unsigned long)m * 60UL + (unsigned long)s;
  clockSyncMillis = millis();
  clockSynced = true;
}

void loadGsheetConfig() {
  prefs.begin("gsheet", true);
  gsheetUrl = prefs.getString("url", "");
  prefs.end();
  gsheetUrl.trim();
  if (gsheetUrl.length() == 0 && strlen(DEFAULT_GSHEET_URL) > 0) {
    gsheetUrl = String(DEFAULT_GSHEET_URL);
  }
  if (gsheetUrl.length() > 0) {
    gsheetLastStatus = "Siap (menunggu jadwal kirim)";
  } else {
    gsheetLastStatus = "Belum diatur (buka /gsheet)";
  }
}

void saveGsheetUrl(const String& url) {
  String cleaned = url;
  cleaned.trim();
  prefs.begin("gsheet", false);
  prefs.putString("url", cleaned);
  prefs.end();
  gsheetUrl = cleaned;
  gsheetLastOk = false;
  gsheetLastStatus = gsheetUrl.length() > 0 ? "Tersimpan, menunggu kirim" : "Belum diatur (buka /gsheet)";
}

void loadCloudConfig() {
  prefs.begin("cloud", true);
  cloudUrl = prefs.getString("url", "");
  cloudKey = prefs.getString("key", "");
  prefs.end();
  cloudUrl.trim();
  cloudKey.trim();
  while (cloudUrl.endsWith("/")) cloudUrl.remove(cloudUrl.length() - 1);
  if (cloudUrl.length() == 0 && strlen(DEFAULT_CLOUD_URL) > 0) {
    cloudUrl = String(DEFAULT_CLOUD_URL);
    cloudKey = String(DEFAULT_CLOUD_KEY);
  }
  cloudLastStatus = cloudUrl.length() > 0 ? "Siap sync" : "Nonaktif (buka /cloud)";
}

void saveCloudConfig(const String& url, const String& key) {
  String cu = url;
  String ck = key;
  cu.trim();
  ck.trim();
  while (cu.endsWith("/")) cu.remove(cu.length() - 1);
  prefs.begin("cloud", false);
  prefs.putString("url", cu);
  prefs.putString("key", ck);
  prefs.end();
  cloudUrl = cu;
  cloudKey = ck;
  cloudLastStatus = cloudUrl.length() > 0 ? "Tersimpan, siap sync" : "Nonaktif (buka /cloud)";
}

String buildCloudPage() {
  String h = "<!doctype html><html><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'>";
  h += "<title>Cloud Backend</title><style>body{font-family:Arial,sans-serif;max-width:460px;margin:20px auto;padding:0 14px;background:#f4f7fb;color:#111}";
  h += ".card{background:#fff;border-radius:12px;padding:16px;box-shadow:0 2px 10px rgba(0,0,0,.06)}";
  h += "input{width:100%;box-sizing:border-box;padding:10px;border:1px solid #cbd5e1;border-radius:8px;margin:6px 0 10px}";
  h += "button{width:100%;padding:11px;border:0;border-radius:8px;background:#0f294a;color:#fff;font-weight:bold;cursor:pointer}</style></head><body>";
  h += "<div class='card'><h3>Backend Rust Online (/cloud)</h3>";
  h += "<div style='font-size:13px;color:#475569;margin-bottom:8px'>Status: <b>" + escapeJson(cloudLastStatus) + "</b></div>";
  h += "<label>URL Backend Rust</label><input id='u' value='" + escapeJson(cloudUrl) + "' placeholder='https://smartbedroom.up.railway.app'>";
  h += "<label>API Key (opsional)</label><input id='k' value='" + escapeJson(cloudKey) + "' placeholder='kosongkan jika tanpa key'>";
  h += "<button onclick='sv()'>Simpan Pengaturan Cloud</button><div id='m' style='font-size:13px;margin-top:8px'></div></div>";
  h += "<script>async function sv(){const u=document.getElementById('u').value.trim();const k=document.getElementById('k').value.trim();";
  h += "const r=await fetch('/cloud_save?url='+encodeURIComponent(u)+'&key='+encodeURIComponent(k));const d=await r.json();";
  h += "document.getElementById('m').innerText=d.cloud_status||'Tersimpan.';}</script></body></html>";
  return h;
}

float convertGasToPPM(int rawAdc) {
  if (rawAdc < 15) rawAdc = 15;
  if (rawAdc > 4080) rawAdc = 4080;
  float vOut = ((float)rawAdc / 4095.0f) * 3.3f;
  if (vOut <= 0.05f) vOut = 0.05f;
  if (vOut >= 3.25f) vOut = 3.25f;
  float rs = ((3.3f - vOut) * MQ135_RL_KOHM) / vOut;
  float ratio = rs / MQ135_R0_CLEAN;
  if (ratio <= 0.01f) ratio = 0.01f;
  float ppm = MQ135_PARAM_A * pow(ratio, MQ135_PARAM_B);
  if (ppm < 10.0f) ppm = 10.0f;
  if (ppm > 500.0f) ppm = 500.0f;
  return ppm;
}

float computePrototypeIndex(String& categoryOut) {
  if (!dhtOk || !mqWarmedUp) {
    categoryOut = !mqWarmedUp ? "Pre-heating MQ-135" : "DHT22 belum terbaca";
    return -1.0f;
  }
  float motionScore = (currentMotionPerMin == 0UL) ? 100.0f : (currentMotionPerMin <= 2UL ? 70.0f : 30.0f);
  float soundScore = (currentSoundDBA < 30.0f) ? 100.0f : (currentSoundDBA <= 40.0f ? 65.0f : 25.0f);
  float tempScore = (currentTemp >= 18.0f && currentTemp <= 25.8f)
      ? 100.0f
      : (((currentTemp >= 16.0f && currentTemp < 18.0f) || (currentTemp > 25.8f && currentTemp <= 27.0f)) ? 65.0f : 25.0f);
  float humScore = (currentHumid >= 30.0f && currentHumid <= 50.0f)
      ? 100.0f
      : ((currentHumid > 50.0f && currentHumid <= 60.0f) ? 75.0f : 25.0f);
  float gasScore = (currentGasPPM <= 100.0f) ? 100.0f : (currentGasPPM <= 300.0f ? 60.0f : 20.0f);

  float total = 0.45f * motionScore + 0.20f * soundScore + 0.15f * tempScore + 0.10f * humScore + 0.10f * gasScore;
  total = roundf(total * 100.0f) / 100.0f;
  if (total >= 80.0f) categoryOut = "Indeks tinggi";
  else if (total >= 60.0f) categoryOut = "Indeks sedang";
  else categoryOut = "Indeks rendah";
  return total;
}

void sendRowToGoogleSheet(unsigned long now) {
  if (gsheetUrl.length() == 0) {
    gsheetLastStatus = "URL Apps Script belum diatur";
    return;
  }
  if (WiFi.status() != WL_CONNECTED) {
    gsheetLastOk = false;
    gsheetLastStatus = "WiFi belum terhubung";
    return;
  }

  String dStr, tStr;
  int hTmp = 0, mTmp = 0;
  getDateTimeStrings(dStr, tStr, hTmp, mTmp);

  String category;
  float score = computePrototypeIndex(category);
  bool buzzerOn = (dangerActive || alarmRinging || buzzerContinuous || buzzerBeepMode ||
                   (testBurstEndMs > 0 && (long)(now - testBurstEndMs) < 0));

  String note = "";
  if (dangerActive) note += "BAHAYA: " + dangerReason + "; ";
  if (!mqWarmedUp) note += "Pre-heating MQ-135; ";
  if (!pirWarmedUp) note += "Warm-up PIR; ";
  if (!dhtOk) note += "DHT22 ERR; ";
  if (note.length() == 0) note = "Normal";

  String qs = (gsheetUrl.indexOf('?') >= 0) ? "&" : "?";
  qs += "date=" + urlEncode(dStr);
  qs += "&time=" + urlEncode(tStr);
  qs += "&temp=" + (dhtOk ? String(currentTemp, 1) : String(""));
  qs += "&hum=" + (dhtOk ? String(currentHumid, 1) : String(""));
  qs += "&motion=" + String(currentMotionPerMin);
  qs += "&pir_total=" + String(pirTriggerCount);
  qs += "&sound_dba=" + String(currentSoundDBA, 1);
  qs += "&gas_ppm=" + String(currentGasPPM, 1);
  qs += "&score=" + (score >= 0.0f ? String(score, 2) : String(""));
  qs += "&category=" + urlEncode(category);
  qs += "&fan=" + String(relayState ? "ON" : "OFF");
  qs += "&fan_mode=" + String(autoMode ? "Otomatis" : "Manual");
  qs += "&lamp=" + String(lampState ? "ON" : "OFF");
  qs += "&buzzer=" + String(buzzerOn ? "ON" : "OFF");
  qs += "&note=" + urlEncode(note);

  String fullUrl = gsheetUrl + qs;

  esp_task_wdt_delete(NULL);
  WiFiClientSecure client;
  client.setInsecure();
  client.setTimeout(5);

  HTTPClient http;
  http.setFollowRedirects(HTTPC_STRICT_FOLLOW_REDIRECTS);
  http.setTimeout(6000);

  if (http.begin(client, fullUrl)) {
    int code = http.GET();
    gsheetLastCode = code;
    if (code >= 200 && code < 300) {
      String body = http.getString();
      if (body.indexOf("\"ok\":false") >= 0) {
        gsheetLastOk = false;
        gsheetLastStatus = "Script error: " + body.substring(0, 60);
      } else {
        gsheetLastOk = true;
        gsheetSentCount++;
        gsheetLastStatus = "Terkirim (" + String(gsheetSentCount) + " baris)";
        Serial.printf("[GSHEET] OK HTTP %d | Total baris: %lu\n", code, gsheetSentCount);
      }
    } else {
      gsheetLastOk = false;
      gsheetLastStatus = "HTTP gagal: " + String(code);
      Serial.printf("[GSHEET] Gagal HTTP %d (%s)\n", code, http.errorToString(code).c_str());
    }
    http.end();
  } else {
    gsheetLastOk = false;
    gsheetLastCode = -1;
    gsheetLastStatus = "Gagal membuka koneksi HTTPS";
  }
  esp_task_wdt_add(NULL);
  esp_task_wdt_reset();
}

void evaluateAutoFan(unsigned long now) {
  if (!autoMode) return;
  bool gasHazardDelayMet = false;
  if (mqWarmedUp && currentGasPPM > 100.0f) {
    if (gasHighSinceMs == 0) gasHighSinceMs = now;
    if (now - gasHighSinceMs >= GAS_AUTO_DELAY_MS) {
      gasHazardDelayMet = true;
    }
  } else {
    gasHighSinceMs = 0;
  }

  bool turnOnCond =
      (dhtOk && currentTemp > 27.0f) ||
      (dhtOk && currentHumid > 60.0f) ||
      gasHazardDelayMet ||
      (dhtOk && currentTemp >= 25.9f && currentMotionPerMin >= 3UL);

  bool turnOffCond =
      (!dhtOk || (currentTemp <= 25.8f && currentHumid <= 50.0f)) &&
      (!mqWarmedUp || currentGasPPM <= 100.0f);

  if (turnOnCond) {
    applyRelay(true);
  } else if (turnOffCond) {
    applyRelay(false);
  }
}

void updateSoundSensor(unsigned long now) {
  noInterrupts();
  unsigned long pulses = fc04IsrPulseCount;
  fc04IsrPulseCount = 0;
  interrupts();

  fc04RawPin = digitalRead(FC04_SOUND_PIN);
  if (fc04RawPin != fc04IdleState) {
    pulses += 1;
  }
  fc04WindowActivity += pulses;

  if (now - lastSoundUpdateMs < 250UL) return;
  lastSoundUpdateMs = now;

  float targetRaw = 150.0f;
  float targetDba = 26.0f;
  if (fc04WindowActivity == 0) {
    targetRaw = 150.0f;
    targetDba = 26.0f;
  } else if (fc04WindowActivity <= 8) {
    targetRaw = 800.0f + ((float)fc04WindowActivity / 8.0f) * 1300.0f;
    targetDba = 31.0f + ((float)fc04WindowActivity / 8.0f) * 7.5f;
  } else {
    float extra = (float)(fc04WindowActivity - 8);
    if (extra > 20.0f) extra = 20.0f;
    targetRaw = 2550.0f + (extra / 20.0f) * 1250.0f;
    targetDba = 42.0f + (extra / 20.0f) * 23.0f;
  }

  fc04SmoothedRaw = (0.35f * targetRaw) + (0.65f * fc04SmoothedRaw);
  currentSoundRaw = (int)roundf(fc04SmoothedRaw);
  currentSoundDBA = roundf(((0.35f * targetDba) + (0.65f * currentSoundDBA)) * 10.0f) / 10.0f;

  if (now - fc04WindowStartMs >= FC04_SAMPLE_WINDOW_MS) {
    fc04WindowActivity = fc04WindowActivity / 3;
    fc04WindowStartMs = now;
  }
}

String buildGsheetPage() {
  String html = "<!DOCTYPE html><html><head><meta charset='utf-8'>";
  html += "<meta name='viewport' content='width=device-width,initial-scale=1'>";
  html += "<title>Google Sheets Auto-Log - SmartBedroom</title>";
  html += "<style>body{font-family:sans-serif;max-width:540px;margin:20px auto;padding:0 16px;background:#f8fafc;color:#0f172a}";
  html += ".card{background:#fff;border:1px solid #e2e8f0;border-radius:12px;padding:14px;margin-bottom:12px}";
  html += "h2{font-size:19px;margin:0 0 10px 0}h3{font-size:14px;margin:0 0 8px 0;color:#334155}";
  html += ".muted{font-size:12px;color:#64748b;margin:4px 0}label{display:block;font-size:12px;font-weight:700;margin:8px 0 4px}";
  html += "input{width:100%;box-sizing:border-box;padding:10px;border:1px solid #cbd5e1;border-radius:8px;font-size:13px}";
  html += "button{padding:9px 12px;margin:8px 4px 0 0;border:1px solid #cbd5e1;border-radius:8px;background:#0f172a;color:#fff;cursor:pointer;font-weight:600;font-size:13px}";
  html += "button.sec{background:#fff;color:#0f172a}</style></head><body>";
  html += "<h2>Auto-Rekap Google Sheets (Tiap 1 Menit)</h2>";
  html += "<div class='card'><h3>Status Pengiriman</h3>";
  html += "<div class='muted'>Status: <b>" + escapeJson(gsheetLastStatus) + "</b></div>";
  html += "<div class='muted'>Total Terkirim: <b>" + String(gsheetSentCount) + "</b> baris | HTTP Code: <b>" + String(gsheetLastCode) + "</b></div>";
  html += "<div style='margin-top:8px'><a href='/'>&larr; Kembali ke Dashboard</a></div></div>";

  html += "<div class='card'><h3>URL Google Apps Script Web App</h3>";
  html += "<label>Tempel URL (/exec):</label>";
  html += "<input id='url' value='" + escapeJson(gsheetUrl) + "' placeholder='https://script.google.com/macros/s/.../exec'>";
  html += "<button onclick='saveUrl()'>Simpan &amp; Tes Kirim Sekarang</button>";
  html += "<button class='sec' onclick='testNow()'>Kirim 1 Baris Sekarang</button>";
  html += "<div id='msg' class='muted' style='margin-top:8px'></div></div>";

  html += "<script>";
  html += "async function saveUrl(){const u=document.getElementById('url').value.trim();const m=document.getElementById('msg');";
  html += "m.innerText='Menyimpan & mengirim tes ke Google Sheets...';";
  html += "const r=await fetch('/gsheet_save?url='+encodeURIComponent(u));const d=await r.json();";
  html += "m.innerText=d.gsheet_status||'Tersimpan.';}";
  html += "async function testNow(){const m=document.getElementById('msg');m.innerText='Mengirim data sekarang...';";
  html += "const r=await fetch('/gsheet_test');const d=await r.json();m.innerText=d.gsheet_status||'Selesai.';}";
  html += "</script></body></html>";
  return html;
}

void loadSavedWifi() {
  prefs.begin("wifi", true);
  savedSsid = prefs.getString("ssid", "");
  savedPass = prefs.getString("pass", "");
  prefs.end();
  if (savedSsid.length() == 0) {
    savedSsid = DEFAULT_WIFI_SSID;
    savedPass = DEFAULT_WIFI_PASSWORD;
  }
}

void saveWifiCredentials(const String& ssid, const String& pass) {
  prefs.begin("wifi", false);
  prefs.putString("ssid", ssid);
  prefs.putString("pass", pass);
  prefs.end();
  savedSsid = ssid;
  savedPass = pass;
}

void startApPortal() {
  if (!apFallbackActive) {
    WiFi.mode(WIFI_AP_STA);
    WiFi.softAP(AP_SSID, AP_PASSWORD);
    dnsServer.start(53, "*", WiFi.softAPIP());
    apFallbackActive = true;
    Serial.print(">> Hotspot Portal WiFi Aktif: ");
    Serial.print(AP_SSID);
    Serial.print(" | IP: ");
    Serial.println(WiFi.softAPIP());
  }
}

void stopApPortal() {
  if (apFallbackActive) {
    dnsServer.stop();
    WiFi.softAPdisconnect(true);
    WiFi.mode(WIFI_STA);
    apFallbackActive = false;
  }
}

String buildWifiPage() {
  String staIp = (WiFi.status() == WL_CONNECTED) ? WiFi.localIP().toString() : "Belum terhubung";
  String html = "<!DOCTYPE html><html><head><meta charset='utf-8'>";
  html += "<meta name='viewport' content='width=device-width,initial-scale=1'>";
  html += "<title>Pilih WiFi - SmartBedroom</title>";
  html += "<style>body{font-family:sans-serif;max-width:520px;margin:20px auto;padding:0 16px;background:#f8fafc;color:#0f172a}";
  html += ".card{background:#fff;border:1px solid #e2e8f0;border-radius:12px;padding:14px;margin-bottom:12px}";
  html += "h2{font-size:19px;margin:0 0 10px 0}h3{font-size:14px;margin:0 0 8px 0;color:#334155}";
  html += ".muted{font-size:12px;color:#64748b;margin:4px 0}label{display:block;font-size:12px;font-weight:700;margin:8px 0 4px}";
  html += "input{width:100%;box-sizing:border-box;padding:10px;border:1px solid #cbd5e1;border-radius:8px;font-size:14px}";
  html += "button{padding:9px 12px;margin:6px 4px 0 0;border:1px solid #cbd5e1;border-radius:8px;background:#0f172a;color:#fff;cursor:pointer;font-weight:600;font-size:13px}";
  html += "button.sec{background:#fff;color:#0f172a}.net{display:flex;justify-content:space-between;align-items:center;padding:8px 10px;border:1px solid #e2e8f0;border-radius:8px;margin-top:6px;cursor:pointer}";
  html += ".net:hover{background:#f1f5f9}</style></head><body>";
  html += "<h2>Pengaturan & Pilih WiFi ESP32</h2>";

  html += "<div class='card'><h3>Status Saat Ini</h3>";
  html += "<div class='muted'>Target WiFi: <b>" + escapeJson(savedSsid) + "</b></div>";
  html += "<div class='muted'>IP Lokal STA: <b>" + staIp + "</b></div>";
  html += "<div class='muted'>Hotspot Portal: <b>" + String(AP_SSID) + "</b> (192.168.4.1)</div>";
  html += "<div style='margin-top:8px'><a href='/'>&larr; Kembali ke Kontrol Utama</a></div></div>";

  html += "<div class='card'><h3>1. Scan & Pilih Jaringan WiFi (2.4 GHz)</h3>";
  html += "<button class='sec' onclick='scanWifi()'>Scan WiFi Sekitar</button>";
  html += "<div id='list' class='muted' style='margin-top:8px'>Memindai jaringan WiFi...</div></div>";

  html += "<div class='card'><h3>2. Sambungkan ke WiFi Terpilih</h3>";
  html += "<label>Nama WiFi (SSID)</label><input id='ssid' value='" + escapeJson(savedSsid) + "' placeholder='Pilih dari daftar atau ketik SSID'>";
  html += "<label>Password WiFi</label><input id='pass' type='password' placeholder='Kosongkan jika WiFi terbuka'>";
  html += "<button onclick='saveWifi()'>Simpan &amp; Sambungkan</button>";
  html += "<button class='sec' onclick='resetDefault()'>Reset ke Default (" + String(DEFAULT_WIFI_SSID) + ")</button>";
  html += "<div id='msg' class='muted' style='margin-top:8px'></div></div>";

  html += "<script>";
  html += "async function scanWifi(){const l=document.getElementById('list');l.innerText='Memindai...';";
  html += "try{const r=await fetch('/wifi_scan');const arr=await r.json();";
  html += "if(!arr.length){l.innerText='Tidak ada WiFi ditemukan.';return;}";
  html += "l.innerHTML='';arr.forEach(n=>{const d=document.createElement('div');d.className='net';";
  html += "const s=document.createElement('b');s.textContent=n.ssid;";
  html += "const m=document.createElement('span');m.className='muted';m.textContent=n.rssi+' dBm '+(n.enc?'[Kunci]':'[Terbuka]');";
  html += "d.appendChild(s);d.appendChild(m);";
  html += "d.onclick=()=>{document.getElementById('ssid').value=n.ssid;document.getElementById('pass').focus();};";
  html += "l.appendChild(d);});}catch(e){l.innerText='Gagal scan WiFi.';}}";
  html += "async function saveWifi(){const s=document.getElementById('ssid').value.trim();const p=document.getElementById('pass').value;";
  html += "const m=document.getElementById('msg');if(!s){m.innerText='SSID wajib diisi.';return;}";
  html += "m.innerText='Menyimpan dan menyambungkan...';";
  html += "const r=await fetch('/wifi_save?ssid='+encodeURIComponent(s)+'&pass='+encodeURIComponent(p));";
  html += "const d=await r.json();m.innerText=d.message||'Tersimpan.';}";
  html += "async function resetDefault(){const m=document.getElementById('msg');m.innerText='Mengembalikan ke WiFi default...';";
  html += "const r=await fetch('/wifi_reset');const d=await r.json();document.getElementById('ssid').value=d.ssid||'';m.innerText=d.message||'Direset.';}";
  html += "scanWifi();";
  html += "</script></body></html>";
  return html;
}

String buildPage() {
  String html = "<!DOCTYPE html><html><head><meta charset='utf-8'>";
  html += "<meta name='viewport' content='width=device-width,initial-scale=1'>";
  html += "<title>SmartBedroom ESP32</title>";
  html += "<style>body{font-family:sans-serif;max-width:540px;margin:20px auto;padding:0 16px;background:#f8fafc;color:#0f172a}";
  html += ".card{background:#fff;border:1px solid #e2e8f0;border-radius:12px;padding:14px;margin-bottom:10px}";
  html += "h2{font-size:19px;margin:0 0 12px 0}h3{font-size:14px;margin:0 0 8px 0;color:#334155}";
  html += ".val{font-size:14px;font-weight:700;color:#0f172a}.muted{font-size:12px;color:#64748b;margin-top:4px}";
  html += "button{padding:9px 12px;margin:3px 4px 3px 0;border:1px solid #cbd5e1;border-radius:8px;background:#0f172a;color:#fff;cursor:pointer;font-weight:600;font-size:13px}";
  html += "button.sec{background:#fff;color:#0f172a}</style></head><body>";
  html += "<h2>SmartBedroom ESP32 Control</h2>";

  html += "<div class='card'><h3>Koneksi WiFi</h3>";
  html += "<div id='wf' class='val'>Memuat...</div>";
  html += "<div style='margin-top:8px'><a href='/wifi'><button class='sec' type='button'>Pilih / Ganti WiFi (/wifi)</button></a></div></div>";

  html += "<div class='card'><h3>Auto-Rekap Google Sheets (Tiap 1 Menit)</h3>";
  html += "<div id='gs' class='val'>Memuat status...</div>";
  html += "<div style='margin-top:8px'><a href='/gsheet'><button class='sec' type='button'>Atur URL Google Sheets (/gsheet)</button></a>";
  html += "<button onclick=\"go('/gsheet_test')\">Kirim 1 Baris Sekarang</button></div></div>";

  html += "<div class='card'><h3>Kontrol Relay Kipas (D25)</h3>";
  html += "<div id='rel' class='val'>Memuat status...</div><div class='muted' id='rst'></div><br>";
  html += "<button onclick=\"go('/on')\">Relay ON</button>";
  html += "<button class='sec' onclick=\"go('/off')\">Relay OFF</button>";
  html += "<button class='sec' onclick=\"go('/auto')\">Kipas Otomatis</button>";
  html += "<button class='sec' onclick=\"go('/flip_mode')\">Ubah Active LOW/HIGH</button><br>";
  html += "<button class='sec' onclick=\"go('/raw_low')\">Set D25 = LOW (0V)</button>";
  html += "<button class='sec' onclick=\"go('/raw_high')\">Set D25 = HIGH (3.3V)</button></div>";

  html += "<div class='card'><h3>Kontrol LED (D26) & Buzzer / Alarm (D27)</h3>";
  html += "<div id='act' class='val'>Memuat status...</div><div class='muted' id='alm'></div><div class='muted' id='dng'></div><br>";
  html += "<button onclick=\"go('/lamp_on')\">LED ON</button>";
  html += "<button class='sec' onclick=\"go('/lamp_off')\">LED OFF</button>";
  html += "<button class='sec' onclick=\"go('/lamp_blink')\">LED Kedip</button><br>";
  html += "<button onclick=\"go('/buzzer_test')\">Beep 1s</button>";
  html += "<button onclick=\"go('/buzzer_on')\">Buzzer ON</button>";
  html += "<button class='sec' onclick=\"go('/buzzer_beep')\">Nada Alarm</button>";
  html += "<button class='sec' onclick=\"go('/alarm_stop')\">Matikan Buzzer/Alarm</button></div>";

  html += "<div class='card'><h3>1. DHT22 (D4) - Suhu & Kelembapan</h3><div id='dht' class='val'>Memuat...</div></div>";
  html += "<div class='card'><h3>2. PIR HC-SR501 (D13) - Gerak</h3><div id='pir' class='val'>Memuat...</div>";
  html += "<div class='muted' id='pirSub'></div><div style='margin-top:8px'><button class='sec' onclick=\"go('/pir_reset')\">Reset Hitungan PIR</button></div></div>";
  html += "<div class='card'><h3>3. FC-04 (D35) - Suara</h3><div id='fc04' class='val'>Memuat...</div><div class='muted' id='fc04Sub'></div></div>";
  html += "<div class='card'><h3>4. MQ-135 (D34) - Gas / Asap</h3><div id='mq' class='val'>Memuat...</div><div class='muted' id='mqSub'></div></div>";
  html += "<div class='card'><a href='/update'>Upload Firmware OTA (/update)</a></div>";

  html += "<script>";
  html += "function render(d){";
  html += "document.getElementById('wf').innerText='SSID: '+d.wifi_ssid+' | IP: '+d.wifi_ip;";
  html += "document.getElementById('gs').innerText=d.gsheet_status+' (Total: '+d.gsheet_count+' baris)';";
  html += "document.getElementById('rel').innerText='Relay: '+(d.relay?'ON':'OFF')+(d.auto?' (Otomatis)':' (Manual)')+' | Pin D25: '+d.relay_raw+' ('+(d.relay_active_low?'Active LOW':'Active HIGH')+')';";
  html += "document.getElementById('rst').innerText='Reset terakhir: '+d.reset_reason;";
  html += "document.getElementById('act').innerText='LED: '+(d.lamp?'ON':'OFF')+(d.blink_mode?' (Kedip)':'')+' | Buzzer: '+(d.buzzer?'ON':'OFF');";
  html += "const pad=n=>String(n).padStart(2,'0');";
  html += "document.getElementById('alm').innerText='Alarm: '+(d.alarm_enabled?'ON':'OFF')+' ('+pad(d.alarm_hour)+':'+pad(d.alarm_min)+')'+(d.alarm_ringing?' [BERBUNYI]':'');";
  html += "document.getElementById('dng').innerText=d.danger?('PERINGATAN BAHAYA: '+d.danger_reason):'Peringatan Bahaya: Aman';";
  html += "document.getElementById('dht').innerText=d.dht_ok?(d.temp+' C  |  '+d.hum+' % RH'):'ERROR / TIDAK TERBACA (cek D4, VCC, GND)';";
  html += "document.getElementById('pir').innerText='Pin: '+(d.pir_raw?'HIGH':'LOW')+'  |  Terhitung: '+d.pir_count+'x (Menit ini: '+d.motion_per_min+'x)';";
  html += "document.getElementById('pirSub').innerText=d.pir_warmed?'Status: Siap (debounce 250ms, cooldown 4s)':'Status: Warm-up awal ('+d.pir_warmup_left+'s lagi)';";
  html += "document.getElementById('fc04').innerText=d.sound+' ('+d.sound_dba+' dBA estimasi)';";
  html += "document.getElementById('fc04Sub').innerText='Pin Raw: '+(d.fc04_raw?'HIGH':'LOW')+' (Idle: '+(d.fc04_idle?'HIGH':'LOW')+')';";
  html += "document.getElementById('mq').innerText='ADC: '+d.gas_raw+' ('+d.gas_volt+' V)  |  '+d.gas_ppm+' ppm';";
  html += "document.getElementById('mqSub').innerText=d.preheating?'Status: Pre-heating sensor...':'Status: Siap';";
  html += "}";
  html += "async function go(u){const r=await fetch(u);render(await r.json());}";
  html += "async function poll(){try{const r=await fetch('/data');render(await r.json());}catch(e){}}";
  html += "setInterval(poll,1000);poll();";
  html += "</script></body></html>";
  return html;
}

String buildTelemetryJson() {
  unsigned long now = millis();
  unsigned long warmupLeft = (now < PIR_WARMUP_MS) ? ((PIR_WARMUP_MS - now + 999UL) / 1000UL) : 0UL;
  bool buzzerOn = (dangerActive || alarmRinging || buzzerContinuous || buzzerBeepMode ||
                   (testBurstEndMs > 0 && (long)(now - testBurstEndMs) < 0));

  String dStr, tStr;
  int espH = 0, espM = 0;
  getDateTimeStrings(dStr, tStr, espH, espM);

  String activeIp = (WiFi.status() == WL_CONNECTED)
      ? WiFi.localIP().toString()
      : (apFallbackActive ? WiFi.softAPIP().toString() : String("0.0.0.0"));

  String json = "{";
  json += "\"valid\":true,";
  json += "\"wifi_ssid\":\"" + escapeJson(savedSsid) + "\",";
  json += "\"wifi_ip\":\"" + activeIp + "\",";
  json += "\"ap_active\":" + String(apFallbackActive ? "true" : "false") + ",";
  json += "\"relay\":" + String(relayState ? "true" : "false") + ",";
  json += "\"auto\":" + String(autoMode ? "true" : "false") + ",";
  json += "\"relay_raw\":\"" + String(relayRawLevel == LOW ? "LOW" : "HIGH") + "\",";
  json += "\"relay_active_low\":" + String(relayActiveLow ? "true" : "false") + ",";
  json += "\"lamp\":" + String(lampState ? "true" : "false") + ",";
  json += "\"blink_mode\":" + String(blinkMode ? "true" : "false") + ",";
  json += "\"buzzer\":" + String(buzzerOn ? "true" : "false") + ",";
  json += "\"danger\":" + String(dangerActive ? "true" : "false") + ",";
  json += "\"danger_reason\":\"" + escapeJson(dangerReason) + "\",";
  json += "\"smoke_hazard\":" + String((mqWarmedUp && currentGasRaw >= DANGER_GAS_RAW) ? "true" : "false") + ",";
  json += "\"alarm_enabled\":" + String(alarmEnabled ? "true" : "false") + ",";
  json += "\"alarm_hour\":" + String(alarmHour) + ",";
  json += "\"alarm_min\":" + String(alarmMinute) + ",";
  json += "\"alarm_ringing\":" + String(alarmRinging ? "true" : "false") + ",";
  json += "\"clock_synced\":" + String(clockSynced ? "true" : "false") + ",";
  json += "\"esp_hour\":" + (clockSynced ? String(espH) : String("null")) + ",";
  json += "\"esp_min\":" + (clockSynced ? String(espM) : String("null")) + ",";
  json += "\"dht_ok\":" + String(dhtOk ? "true" : "false") + ",";
  json += "\"temp\":" + String(currentTemp, 1) + ",";
  json += "\"hum\":" + String(currentHumid, 1) + ",";
  json += "\"pir_raw\":" + String(pirRawPin) + ",";
  json += "\"pir_warmed\":" + String(pirWarmedUp ? "true" : "false") + ",";
  json += "\"pir_warmup_left\":" + String(warmupLeft) + ",";
  json += "\"pir_count\":" + String(pirTriggerCount) + ",";
  json += "\"motion_per_min\":" + String(currentMotionPerMin) + ",";
  json += "\"fc04_raw\":" + String(fc04RawPin) + ",";
  json += "\"fc04_idle\":" + String(fc04IdleState) + ",";
  json += "\"sound\":" + String(currentSoundRaw) + ",";
  json += "\"sound_raw\":" + String(currentSoundRaw) + ",";
  json += "\"sound_dba\":" + String(currentSoundDBA, 1) + ",";
  json += "\"gas\":" + String(currentGasRaw) + ",";
  json += "\"gas_raw\":" + String(currentGasRaw) + ",";
  json += "\"gas_volt\":" + String(currentGasVolt, 2) + ",";
  json += "\"gas_ppm\":" + String(currentGasPPM, 1) + ",";
  json += "\"preheating\":" + String(!mqWarmedUp ? "true" : "false") + ",";
  json += "\"gsheet_configured\":" + String(gsheetUrl.length() > 0 ? "true" : "false") + ",";
  json += "\"gsheet_ok\":" + String(gsheetLastOk ? "true" : "false") + ",";
  json += "\"gsheet_count\":" + String(gsheetSentCount) + ",";
  json += "\"gsheet_code\":" + String(gsheetLastCode) + ",";
  json += "\"gsheet_status\":\"" + escapeJson(gsheetLastStatus) + "\",";
  json += "\"cloud_configured\":" + String(cloudUrl.length() > 0 ? "true" : "false") + ",";
  json += "\"cloud_status\":\"" + escapeJson(cloudLastStatus) + "\",";
  json += "\"reset_reason\":\"" + resetReasonStr + "\"";
  json += "}";
  return json;
}

void sendDataJson() {
  server.sendHeader("Access-Control-Allow-Origin", "*");
  server.sendHeader("Connection", "close");
  server.send(200, "application/json", buildTelemetryJson());
}

String getCmdQueryParam(const String& cmd, const String& key) {
  int q = cmd.indexOf('?');
  if (q < 0) return "";
  String query = cmd.substring(q + 1);
  String token = key + "=";
  int start = 0;
  while (start < (int)query.length()) {
    int amp = query.indexOf('&', start);
    if (amp < 0) amp = query.length();
    String pair = query.substring(start, amp);
    if (pair.startsWith(token)) return pair.substring(token.length());
    start = amp + 1;
  }
  return "";
}

void executeRemoteCommand(const String& rawCmd) {
  String cmd = rawCmd;
  cmd.trim();
  int q = cmd.indexOf('?');
  String path = (q >= 0) ? cmd.substring(0, q) : cmd;

  if (path == "/on") {
    autoMode = false;
    applyRelay(true);
  } else if (path == "/off") {
    autoMode = false;
    applyRelay(false);
  } else if (path == "/auto") {
    autoMode = true;
    evaluateAutoFan(millis());
  } else if (path == "/manual") {
    autoMode = false;
  } else if (path == "/lamp_on") {
    blinkMode = false;
    lampState = true;
    digitalWrite(LAMP_PIN, HIGH);
  } else if (path == "/lamp_off") {
    blinkMode = false;
    lampState = false;
    digitalWrite(LAMP_PIN, LOW);
  } else if (path == "/lamp_blink") {
    blinkMode = !blinkMode;
    if (!blinkMode) {
      lampState = false;
      digitalWrite(LAMP_PIN, LOW);
    }
  } else if (path == "/buzzer_test" || path == "/buzz_test") {
    buzzerContinuous = false;
    buzzerBeepMode = false;
    testBurstEndMs = millis() + 1000UL;
  } else if (path == "/buzzer_on") {
    buzzerBeepMode = false;
    buzzerContinuous = true;
  } else if (path == "/buzzer_beep") {
    buzzerContinuous = false;
    buzzerBeepMode = true;
  } else if (path == "/buzzer_off" || path == "/alarm_stop") {
    alarmRinging = false;
    buzzerContinuous = false;
    buzzerBeepMode = false;
    testBurstEndMs = 0;
    if (dangerActive) dangerMuteUntilMs = millis() + DANGER_MUTE_MS;
    setBuzzer(0);
  } else if (path == "/pir_reset") {
    pirTriggerCount = 0;
    pirWindowCount = 0;
    currentMotionPerMin = 0;
  } else if (path == "/time_sync") {
    String hStr = getCmdQueryParam(cmd, "h");
    String mStr = getCmdQueryParam(cmd, "m");
    String sStr = getCmdQueryParam(cmd, "s");
    if (hStr.length() > 0 && mStr.length() > 0) {
      setEspClock(hStr.toInt(), mStr.toInt(), sStr.length() > 0 ? sStr.toInt() : 0);
    }
  } else if (path == "/alarm_set") {
    String hStr = getCmdQueryParam(cmd, "hour");
    String mStr = getCmdQueryParam(cmd, "min");
    String eStr = getCmdQueryParam(cmd, "en");
    String nhStr = getCmdQueryParam(cmd, "now_h");
    String nmStr = getCmdQueryParam(cmd, "now_m");
    String nsStr = getCmdQueryParam(cmd, "now_s");
    if (hStr.length() > 0) alarmHour = constrain(hStr.toInt(), 0, 23);
    if (mStr.length() > 0) alarmMinute = constrain(mStr.toInt(), 0, 59);
    if (eStr.length() > 0) alarmEnabled = (eStr.toInt() != 0);
    if (nhStr.length() > 0 && nmStr.length() > 0) {
      setEspClock(nhStr.toInt(), nmStr.toInt(), nsStr.length() > 0 ? nsStr.toInt() : 0);
    }
    if (!alarmEnabled) {
      alarmRinging = false;
      setBuzzer(0);
    }
    lastAlarmTriggeredDayMin = -1;
  }
}

void syncCloudBackend(unsigned long now) {
  if (cloudUrl.length() == 0 || WiFi.status() != WL_CONNECTED) return;
  if (now - lastCloudSyncMs < CLOUD_SYNC_INTERVAL_MS) return;
  lastCloudSyncMs = now;

  String endpoint = cloudUrl + "/api/telemetry";
  String payload = buildTelemetryJson();

  esp_task_wdt_delete(NULL);
  HTTPClient http;
  http.setTimeout(3000);
  WiFiClientSecure tlsClient;
  bool began = false;
  if (endpoint.startsWith("https://")) {
    tlsClient.setInsecure();
    tlsClient.setTimeout(3);
    began = http.begin(tlsClient, endpoint);
  } else {
    began = http.begin(endpoint);
  }
  if (!began) {
    cloudLastStatus = "Gagal koneksi cloud";
    esp_task_wdt_add(NULL);
    esp_task_wdt_reset();
    return;
  }

  http.addHeader("Content-Type", "application/json");
  if (cloudKey.length() > 0) http.addHeader("X-Api-Key", cloudKey);
  int code = http.POST(payload);
  if (code >= 200 && code < 300) {
    cloudLastStatus = "Online (HTTP " + String(code) + ")";
    String body = http.getString();
    int arrStart = body.indexOf("\"commands\":[");
    if (arrStart >= 0) {
      int pos = arrStart + 12;
      int arrEnd = body.indexOf(']', pos);
      while (pos >= 0 && arrEnd > pos) {
        int q1 = body.indexOf('"', pos);
        if (q1 < 0 || q1 >= arrEnd) break;
        int q2 = body.indexOf('"', q1 + 1);
        if (q2 < 0 || q2 >= arrEnd) break;
        String cmd = body.substring(q1 + 1, q2);
        if (cmd.length() > 0) {
          Serial.printf("[CLOUD CMD] Eksekusi: %s\n", cmd.c_str());
          executeRemoteCommand(cmd);
        }
        pos = q2 + 1;
      }
    }
  } else {
    cloudLastStatus = "Sync gagal (" + String(code) + ")";
  }
  http.end();
  esp_task_wdt_add(NULL);
  esp_task_wdt_reset();
}

void initTaskWatchdog() {
  esp_task_wdt_config_t twdtConfig = {
    .timeout_ms = WDT_TIMEOUT_MS,
    .idle_core_mask = 0,
    .trigger_panic = true
  };
  if (esp_task_wdt_reconfigure(&twdtConfig) != ESP_OK) {
    esp_task_wdt_init(&twdtConfig);
  }
  esp_task_wdt_add(NULL);
}

void setup() {
  Serial.begin(115200);
  delay(200);

  resetReasonStr = String(resetReasonToString(esp_reset_reason()));
  loadSavedWifi();
  loadGsheetConfig();
  loadCloudConfig();

  pinMode(RELAY_PIN, OUTPUT);
  pinMode(LAMP_PIN, OUTPUT);
  pinMode(BUZZER_PIN, OUTPUT);
  pinMode(PIR_PIN, INPUT_PULLDOWN);
  pinMode(FC04_SOUND_PIN, INPUT);
  applyRelay(false);
  digitalWrite(LAMP_PIN, LOW);
  digitalWrite(BUZZER_PIN, LOW);

  dht.begin();

  int highCount = 0;
  for (int i = 0; i < 20; i++) {
    if (digitalRead(FC04_SOUND_PIN) == HIGH) highCount++;
    delay(10);
  }
  fc04IdleState = (highCount >= 10) ? HIGH : LOW;
  attachInterrupt(digitalPinToInterrupt(FC04_SOUND_PIN), onSoundPulse, CHANGE);
  fc04WindowStartMs = millis();
  lastSoundUpdateMs = millis();
  pirWindowStartMs = millis();

  WiFi.persistent(false);
  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);
  WiFi.setSleep(false);
  WiFi.begin(savedSsid.c_str(), savedPass.c_str());
  Serial.println("\n=== SMARTBEDROOM ESP32 ===");
  Serial.print("Reset Reason     : "); Serial.println(resetReasonStr);
  Serial.print("Menyambungkan ke : "); Serial.println(savedSsid);

  unsigned long wifiStart = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - wifiStart < 12000UL) {
    delay(300);
    Serial.print(".");
  }
  Serial.println();

  if (WiFi.status() == WL_CONNECTED) {
    startNtpIfConnected();
    Serial.println(">> WiFi Tersambung!");
    Serial.print("   SSID      : "); Serial.println(WiFi.SSID());
    Serial.print("   IP Web/OTA: "); Serial.println(WiFi.localIP());
  } else {
    startApPortal();
    WiFi.begin(savedSsid.c_str(), savedPass.c_str());
  }
  WiFi.setTxPower(WIFI_POWER_15dBm);
  lastWifiCheckMs = millis();

  server.on("/", HTTP_GET, []() {
    server.sendHeader("Connection", "close");
    server.send(200, "text/html", buildPage());
  });
  server.on("/wifi", HTTP_GET, []() {
    server.sendHeader("Connection", "close");
    server.send(200, "text/html", buildWifiPage());
  });
  server.on("/wifi_scan", HTTP_GET, []() {
    esp_task_wdt_reset();
    int n = WiFi.scanNetworks(false, false);
    esp_task_wdt_reset();
    String json = "[";
    for (int i = 0; i < n; i++) {
      String ssid = WiFi.SSID(i);
      if (ssid.length() == 0) continue;
      if (json.length() > 1) json += ",";
      json += "{\"ssid\":\"" + escapeJson(ssid) + "\",";
      json += "\"rssi\":" + String(WiFi.RSSI(i)) + ",";
      json += "\"enc\":" + String(WiFi.encryptionType(i) != WIFI_AUTH_OPEN ? "true" : "false") + "}";
    }
    json += "]";
    WiFi.scanDelete();
    server.sendHeader("Access-Control-Allow-Origin", "*");
    server.sendHeader("Connection", "close");
    server.send(200, "application/json", json);
  });
  server.on("/wifi_save", HTTP_GET, []() {
    String newSsid = server.hasArg("ssid") ? server.arg("ssid") : "";
    String newPass = server.hasArg("pass") ? server.arg("pass") : "";
    newSsid.trim();
    if (newSsid.length() == 0) {
      server.sendHeader("Connection", "close");
      server.send(400, "application/json", "{\"ok\":false,\"message\":\"SSID tidak boleh kosong\"}");
      return;
    }
    saveWifiCredentials(newSsid, newPass);
    pendingWifiSwitch = true;
    pendingWifiSwitchAtMs = millis() + 400UL;
    server.sendHeader("Access-Control-Allow-Origin", "*");
    server.sendHeader("Connection", "close");
    server.send(200, "application/json",
      "{\"ok\":true,\"ssid\":\"" + escapeJson(newSsid) + "\",\"message\":\"WiFi tersimpan. Menyambungkan ke " + escapeJson(newSsid) + "...\"}");
  });
  server.on("/wifi_reset", HTTP_GET, []() {
    saveWifiCredentials(DEFAULT_WIFI_SSID, DEFAULT_WIFI_PASSWORD);
    pendingWifiSwitch = true;
    pendingWifiSwitchAtMs = millis() + 400UL;
    server.sendHeader("Access-Control-Allow-Origin", "*");
    server.sendHeader("Connection", "close");
    server.send(200, "application/json",
      "{\"ok\":true,\"ssid\":\"" + String(DEFAULT_WIFI_SSID) + "\",\"message\":\"Direset ke default " + String(DEFAULT_WIFI_SSID) + ", menyambungkan...\"}");
  });
  server.on("/gsheet", HTTP_GET, []() {
    server.sendHeader("Connection", "close");
    server.send(200, "text/html", buildGsheetPage());
  });
  server.on("/gsheet_save", HTTP_GET, []() {
    String u = server.hasArg("url") ? server.arg("url") : "";
    saveGsheetUrl(u);
    if (gsheetUrl.length() > 0) {
      pendingGsheetTest = true;
    }
    sendDataJson();
  });
  server.on("/gsheet_test", HTTP_GET, []() {
    pendingGsheetTest = true;
    sendDataJson();
  });
  server.on("/cloud", HTTP_GET, []() {
    server.sendHeader("Connection", "close");
    server.send(200, "text/html", buildCloudPage());
  });
  server.on("/cloud_save", HTTP_GET, []() {
    String u = server.hasArg("url") ? server.arg("url") : "";
    String k = server.hasArg("key") ? server.arg("key") : "";
    saveCloudConfig(u, k);
    lastCloudSyncMs = 0;
    sendDataJson();
  });
  server.on("/data", HTTP_GET, sendDataJson);

  server.on("/on", HTTP_GET, []() {
    autoMode = false;
    applyRelay(true);
    sendDataJson();
  });
  server.on("/off", HTTP_GET, []() {
    autoMode = false;
    applyRelay(false);
    sendDataJson();
  });
  server.on("/auto", HTTP_GET, []() {
    autoMode = true;
    evaluateAutoFan(millis());
    sendDataJson();
  });
  server.on("/manual", HTTP_GET, []() {
    autoMode = false;
    sendDataJson();
  });

  server.on("/raw_low", HTTP_GET, []() {
    autoMode = false;
    relayRawLevel = LOW;
    relayState = relayActiveLow;
    digitalWrite(RELAY_PIN, LOW);
    sendDataJson();
  });
  server.on("/raw_high", HTTP_GET, []() {
    autoMode = false;
    relayRawLevel = HIGH;
    relayState = !relayActiveLow;
    digitalWrite(RELAY_PIN, HIGH);
    sendDataJson();
  });
  server.on("/flip_mode", HTTP_GET, []() {
    relayActiveLow = !relayActiveLow;
    applyRelay(relayState);
    sendDataJson();
  });
  server.on("/pir_reset", HTTP_GET, []() {
    pirTriggerCount = 0;
    pirWindowCount = 0;
    currentMotionPerMin = 0;
    sendDataJson();
  });

  server.on("/lamp_on", HTTP_GET, []() {
    blinkMode = false;
    lampState = true;
    digitalWrite(LAMP_PIN, HIGH);
    sendDataJson();
  });
  server.on("/lamp_off", HTTP_GET, []() {
    blinkMode = false;
    lampState = false;
    digitalWrite(LAMP_PIN, LOW);
    sendDataJson();
  });
  server.on("/lamp_blink", HTTP_GET, []() {
    blinkMode = !blinkMode;
    if (!blinkMode) {
      lampState = false;
      digitalWrite(LAMP_PIN, LOW);
    }
    sendDataJson();
  });

  server.on("/buzzer_test", HTTP_GET, []() {
    buzzerContinuous = false;
    buzzerBeepMode = false;
    testBurstEndMs = millis() + 1000UL;
    sendDataJson();
  });
  server.on("/buzzer_on", HTTP_GET, []() {
    buzzerBeepMode = false;
    buzzerContinuous = true;
    sendDataJson();
  });
  server.on("/buzzer_beep", HTTP_GET, []() {
    buzzerContinuous = false;
    buzzerBeepMode = true;
    sendDataJson();
  });
  server.on("/buzzer_off", HTTP_GET, []() {
    alarmRinging = false;
    buzzerContinuous = false;
    buzzerBeepMode = false;
    testBurstEndMs = 0;
    if (dangerActive) dangerMuteUntilMs = millis() + DANGER_MUTE_MS;
    setBuzzer(0);
    sendDataJson();
  });

  server.on("/time_sync", HTTP_GET, []() {
    if (server.hasArg("h") && server.hasArg("m")) {
      int h = server.arg("h").toInt();
      int m = server.arg("m").toInt();
      int s = server.hasArg("s") ? server.arg("s").toInt() : 0;
      setEspClock(h, m, s);
    }
    sendDataJson();
  });

  server.on("/alarm_set", HTTP_GET, []() {
    if (server.hasArg("hour")) alarmHour = constrain(server.arg("hour").toInt(), 0, 23);
    if (server.hasArg("min"))  alarmMinute = constrain(server.arg("min").toInt(), 0, 59);
    if (server.hasArg("en"))   alarmEnabled = (server.arg("en").toInt() != 0);
    if (server.hasArg("now_h") && server.hasArg("now_m")) {
      int nh = server.arg("now_h").toInt();
      int nm = server.arg("now_m").toInt();
      int ns = server.arg("now_s") ? server.arg("now_s").toInt() : 0;
      setEspClock(nh, nm, ns);
    }
    if (!alarmEnabled) {
      alarmRinging = false;
      setBuzzer(0);
    }
    lastAlarmTriggeredDayMin = -1;
    sendDataJson();
  });

  server.on("/alarm_stop", HTTP_GET, []() {
    alarmRinging = false;
    buzzerContinuous = false;
    buzzerBeepMode = false;
    testBurstEndMs = 0;
    if (dangerActive) dangerMuteUntilMs = millis() + DANGER_MUTE_MS;
    setBuzzer(0);
    sendDataJson();
  });

  Update.onProgress([](size_t curr, size_t total) {
    esp_task_wdt_reset();
  });
  server.onNotFound([]() {
    if (apFallbackActive) {
      server.sendHeader("Location", String("http://") + WiFi.softAPIP().toString() + "/wifi", true);
      server.sendHeader("Connection", "close");
      server.send(302, "text/plain", "");
    } else {
      server.sendHeader("Connection", "close");
      server.send(404, "text/plain", "Not found: " + server.uri());
    }
  });
  httpUpdater.setup(&server, "/update");
  server.begin();
  discoveryUdp.begin(DISCOVERY_UDP_PORT);

  ArduinoOTA.setHostname("SmartSleep-ESP32");
  ArduinoOTA.setPassword("smartsleep");
  ArduinoOTA.onStart([]() {
    esp_task_wdt_delete(NULL);
    detachInterrupt(digitalPinToInterrupt(FC04_SOUND_PIN));
    applyRelay(false);
    autoMode = false;
    alarmRinging = false;
    blinkMode = false;
    buzzerContinuous = false;
    buzzerBeepMode = false;
    digitalWrite(LAMP_PIN, LOW);
    setBuzzer(0);
    Serial.println("\n>> OTA Start...");
  });
  ArduinoOTA.onEnd([]() { Serial.println("\n>> OTA Selesai! Reboot..."); });
  ArduinoOTA.onProgress([](unsigned int progress, unsigned int total) {
    if (total > 0) Serial.printf(">> OTA: %u%%\r", (progress * 100U) / total);
  });
  ArduinoOTA.onError([](ota_error_t err) {
    Serial.printf(">> OTA Error [%u]\n", err);
    esp_task_wdt_add(NULL);
  });
  ArduinoOTA.begin();

  // Beep & kedip singkat tanda siap
  digitalWrite(LAMP_PIN, HIGH);
  tone(BUZZER_PIN, 2200);
  delay(150);
  noTone(BUZZER_PIN);
  digitalWrite(BUZZER_PIN, LOW);
  digitalWrite(LAMP_PIN, LOW);

  initTaskWatchdog();
}

void loop() {
  esp_task_wdt_reset();
  if (apFallbackActive) {
    dnsServer.processNextRequest();
  }
  server.handleClient();
  ArduinoOTA.handle();

  int pktSize = discoveryUdp.parsePacket();
  if (pktSize > 0) {
    char buf[48];
    int n = discoveryUdp.read(buf, sizeof(buf) - 1);
    if (n > 0) {
      buf[n] = '\0';
      String msg = String(buf);
      msg.trim();
      if (msg == "SMARTSLEEP_DISCOVER") {
        String activeIp = (WiFi.status() == WL_CONNECTED)
                              ? WiFi.localIP().toString()
                              : WiFi.softAPIP().toString();
        String reply = "SMARTSLEEP_ESP32:" + activeIp;
        discoveryUdp.beginPacket(discoveryUdp.remoteIP(), discoveryUdp.remotePort());
        discoveryUdp.print(reply);
        discoveryUdp.endPacket();
      }
    }
  }

  unsigned long now = millis();

  // Terapkan pergantian WiFi yang dijadwalkan dari /wifi_save atau /wifi_reset
  if (pendingWifiSwitch && (long)(now - pendingWifiSwitchAtMs) >= 0) {
    pendingWifiSwitch = false;
    startApPortal();
    WiFi.disconnect(false, false);
    WiFi.begin(savedSsid.c_str(), savedPass.c_str());
    lastWifiCheckMs = now;
    Serial.print("[WiFi] Menyambungkan ke SSID pilihan: ");
    Serial.println(savedSsid);
  }

  // Jaga koneksi WiFi tetap pulih otomatis atau aktifkan hotspot /wifi jika router hilang
  if (now - lastWifiCheckMs >= WIFI_RETRY_INTERVAL_MS) {
    lastWifiCheckMs = now;
    if (WiFi.status() != WL_CONNECTED) {
      startApPortal();
      Serial.print("[WiFi] Mencoba sambung ke: ");
      Serial.println(savedSsid);
      WiFi.disconnect(false, false);
      WiFi.begin(savedSsid.c_str(), savedPass.c_str());
    } else {
      startNtpIfConnected();
      if (apFallbackActive) {
        stopApPortal();
        Serial.print("[WiFi] Pulih ke STA IP: ");
        Serial.println(WiFi.localIP());
      }
    }
  }

  // Kontrol cepat via Serial Monitor
  if (Serial.available()) {
    char c = (char)Serial.read();
    if (c == '1') { blinkMode = false; lampState = true; digitalWrite(LAMP_PIN, HIGH); }
    else if (c == '2') { blinkMode = false; lampState = false; digitalWrite(LAMP_PIN, LOW); }
    else if (c == '3') { blinkMode = !blinkMode; }
    else if (c == '4') { buzzerContinuous = false; buzzerBeepMode = false; testBurstEndMs = now + 1000UL; }
    else if (c == '5') { buzzerBeepMode = false; buzzerContinuous = true; }
    else if (c == 'g') { pendingGsheetTest = true; }
    else if (c == '0') { alarmRinging = false; blinkMode = false; lampState = false; buzzerContinuous = false; buzzerBeepMode = false; testBurstEndMs = 0; digitalWrite(LAMP_PIN, LOW); setBuzzer(0); }
  }

  // Cek jadwal alarm bangun
  if (alarmEnabled && !alarmRinging) {
    String dTmp, tTmp;
    int eh = 0, em = 0;
    if (getDateTimeStrings(dTmp, tTmp, eh, em)) {
      int dayMin = eh * 60 + em;
      if (eh == alarmHour && em == alarmMinute && lastAlarmTriggeredDayMin != dayMin) {
        lastAlarmTriggeredDayMin = dayMin;
        alarmRinging = true;
      }
    }
  }

  // LED & Buzzer
  if (blinkMode && (now - lastBlinkMs >= 500UL)) {
    lastBlinkMs = now;
    lampState = !lampState;
    digitalWrite(LAMP_PIN, lampState ? HIGH : LOW);
  }

  if (dangerActive && (long)(now - dangerMuteUntilMs) >= 0) {
    // Sirene peringatan tanda bahaya (alternating cepat dua nada tinggi)
    unsigned long phase = now % 360UL;
    setBuzzer(phase < 180UL ? 3100 : 2350);
  } else if (buzzerContinuous) {
    setBuzzer(2200);
  } else if (alarmRinging || buzzerBeepMode) {
    unsigned long phase = now % 1000UL;
    if (phase < 150UL) setBuzzer(2200);
    else if (phase < 250UL) setBuzzer(0);
    else if (phase < 400UL) setBuzzer(2600);
    else setBuzzer(0);
  } else if (testBurstEndMs > 0 && (long)(now - testBurstEndMs) < 0) {
    setBuzzer(2200);
  } else {
    testBurstEndMs = 0;
    setBuzzer(0);
  }

  // 1. DHT22 (baca tiap 1 detik)
  if (now - lastDhtReadMs >= 1000UL) {
    lastDhtReadMs = now;
    float t = dht.readTemperature();
    float h = dht.readHumidity();
    dhtOk = isfinite(t) && isfinite(h) && h >= 0.0f && h <= 100.0f;
    if (dhtOk) {
      currentTemp = roundf(t * 10.0f) / 10.0f;
      currentHumid = roundf(h * 10.0f) / 10.0f;
    }
  }

  // 2. FC-04 Suara
  updateSoundSensor(now);

  // 3. MQ-135 Gas
  mqWarmedUp = (now >= MQ135_PREHEAT_MS);
  currentGasRaw = analogRead(MQ135_PIN);
  currentGasVolt = ((float)currentGasRaw / 4095.0f) * 3.3f;
  currentGasPPM = roundf(convertGasToPPM(currentGasRaw) * 10.0f) / 10.0f;

  // 4. PIR HC-SR501 + Jendela 60 detik (motion_per_min)
  if (now - pirWindowStartMs >= PIR_WINDOW_MS) {
    currentMotionPerMin = pirWindowCount;
    pirWindowCount = 0;
    pirWindowStartMs = now;
  }
  pirRawPin = digitalRead(PIR_PIN);
  pirWarmedUp = (now >= PIR_WARMUP_MS);
  if (!pirWarmedUp) {
    pirHighSinceMs = 0;
    pirStableTriggered = false;
  } else {
    if (pirRawPin == HIGH) {
      if (pirHighSinceMs == 0) pirHighSinceMs = now;
      if (!pirStableTriggered &&
          (now - pirHighSinceMs >= PIR_DEBOUNCE_MS) &&
          (now - lastPirTriggerMs >= PIR_COOLDOWN_MS)) {
        pirTriggerCount++;
        pirWindowCount++;
        if (pirWindowCount > currentMotionPerMin) {
          currentMotionPerMin = pirWindowCount;
        }
        lastPirTriggerMs = now;
        pirStableTriggered = true;
      }
    } else {
      pirHighSinceMs = 0;
      pirStableTriggered = false;
    }
  }

  // 5. Evaluasi Kipas Otomatis & Peringatan Bahaya Asap/Suhu
  evaluateAutoFan(now);

  bool gasExtreme = mqWarmedUp && (currentGasRaw >= DANGER_GAS_RAW);
  bool tempExtreme = dhtOk && (currentTemp >= DANGER_TEMP_HIGH_C || currentTemp <= DANGER_TEMP_LOW_C);
  bool rawDanger = gasExtreme || tempExtreme;
  bool safeClear = (!mqWarmedUp || currentGasRaw < DANGER_GAS_CLEAR_RAW) &&
                   (!dhtOk || (currentTemp < (DANGER_TEMP_HIGH_C - DANGER_TEMP_HYST_C) &&
                               currentTemp > (DANGER_TEMP_LOW_C + DANGER_TEMP_HYST_C)));

  if (rawDanger) {
    if (dangerSinceMs == 0) dangerSinceMs = now;
    if (now - dangerSinceMs >= DANGER_HOLD_MS) {
      dangerActive = true;
      if (gasExtreme && tempExtreme) {
        dangerReason = "ASAP/GAS PEKAT & SUHU EKSTREM";
      } else if (gasExtreme) {
        dangerReason = "ASAP / GAS PEKAT (ADC " + String(currentGasRaw) + ")";
      } else if (currentTemp >= DANGER_TEMP_HIGH_C) {
        dangerReason = "SUHU SANGAT PANAS (" + String(currentTemp, 1) + " C)";
      } else {
        dangerReason = "SUHU SANGAT DINGIN (" + String(currentTemp, 1) + " C)";
      }
    }
  } else if (safeClear) {
    dangerSinceMs = 0;
    dangerActive = false;
    dangerReason = "";
    dangerMuteUntilMs = 0;
  }

  // 6. Auto-Rekap ke Google Sheets tiap 1 menit (plus kirim awal setelah 10 detik menyala)
  if (pendingGsheetTest) {
    pendingGsheetTest = false;
    lastGsheetAttemptMs = now;
    gsheetFirstSent = true;
    sendRowToGoogleSheet(now);
  } else if (gsheetUrl.length() > 0 && WiFi.status() == WL_CONNECTED) {
    if (!gsheetFirstSent && now >= GSHEET_FIRST_LOG_MS) {
      gsheetFirstSent = true;
      lastGsheetAttemptMs = now;
      sendRowToGoogleSheet(now);
    } else if (gsheetFirstSent && (now - lastGsheetAttemptMs >= GSHEET_LOG_INTERVAL_MS)) {
      lastGsheetAttemptMs = now;
      sendRowToGoogleSheet(now);
    }
  }

  syncCloudBackend(now);

  static unsigned long lastLog = 0;
  if (now - lastLog >= 2000UL) {
    lastLog = now;
    Serial.printf("[LIVE] RELAY=%s(%s) LED=%s BZR=%s | ",
                  relayState ? "ON" : "OFF",
                  autoMode ? "AUTO" : "MAN",
                  lampState ? "ON" : "OFF",
                  (activeFreq > 0) ? "ON" : "OFF");
    if (dhtOk) {
      Serial.printf("DHT22=%.1fC/%.1f%% | ", currentTemp, currentHumid);
    } else {
      Serial.print("DHT22=ERR | ");
    }
    Serial.printf("PIR=%s(%lux) | FC04=%s(%.1fdBA) | MQ135=%d(%.1fppm) | GS=%s\n",
                  pirRawPin == HIGH ? "HIGH" : "LOW",
                  pirTriggerCount,
                  fc04RawPin == HIGH ? "HIGH" : "LOW",
                  currentSoundDBA,
                  currentGasRaw,
                  currentGasPPM,
                  gsheetLastStatus.c_str());
  }

  delay(20);
}
