#include <Wire.h>
#include <Adafruit_ADS1X15.h>
#include <ESP8266WiFi.h>
#include <WiFiManager.h>
#include <PubSubClient.h>
#include <Adafruit_INA219.h>
#include <Servo.h>
#include <ESP8266HTTPClient.h>
#include <WiFiClientSecureBearSSL.h>
#include <ArduinoJson.h>
#include <time.h>

// ==========================================
// Sensor & Aktuator
// ==========================================
Servo panelServo;
Adafruit_INA219 panel(0x40);
Adafruit_INA219 battery(0x41);
Adafruit_INA219 turbin(0x44);

// ==========================================
// Topik MQTT
// ==========================================
const char* mqtt_server = "broker.emqx.io";
WiFiClient espClient;
PubSubClient client(espClient);

const char* topic_data = "pompa-cerdas/data";

const char* topic_tandon_set = "pompa-cerdas/tandon/set";
const char* topic_tandon_status = "pompa-cerdas/tandon/status";
const char* topic_tandon_mode = "pompa-cerdas/tandon/mode";

const char* topic_pembersih_set = "pompa-cerdas/pembersih/set";
const char* topic_pembersih_status = "pompa-cerdas/pembersih/status";
const char* topic_pembersih_mode = "pompa-cerdas/pembersih/mode";

const char* topic_penyiraman_set = "pompa-cerdas/penyiraman/set";
const char* topic_penyiraman_status = "pompa-cerdas/penyiraman/status";
const char* topic_penyiraman_mode = "pompa-cerdas/penyiraman/mode";

// ==========================================
// FIREBASE REALTIME DATABASE
// ==========================================
const char* FIREBASE_HOST = "hybrid-energy-7e9ea-default-rtdb.asia-southeast1.firebasedatabase.app";
// Jika Firebase Rules TIDAK public, isi token/secret di sini, contoh: "AbCdEf123..."
// Kosongkan ("") jika rules sudah diset public untuk testing.
const char* FIREBASE_AUTH = "";

BearSSL::WiFiClientSecure httpsClient;   // instance tunggal, dipakai ulang (hemat heap)

String firebaseUrl(const String &path) {
  String url = "https://" + String(FIREBASE_HOST) + path + ".json";
  if (strlen(FIREBASE_AUTH) > 0) {
    url += "?auth=" + String(FIREBASE_AUTH);
  }
  return url;
}

// ==========================================
// PIN DEFINISI
// ==========================================
#define POMPA_TANDON    D5
#define TRIG            D6
#define ECHO            D7
#define RELAY_PEMBERSIH D4
#define POMPA_PENYIRAMAN D3
#define PIN_SERVO       D8
#define MAX_JADWAL_ENTRIES 15

// ==========================================
// KONSTANTA
// ==========================================
const float BATTERY_EMPTY      = 11.3;
const float BATTERY_FULL       = 12.7;
const float MAX_LOAD_CURRENT   = 5.0;   // Ampere
const float TANK_HEIGHT        = 50.0;  // cm

const unsigned long SCHEDULE_FETCH_INTERVAL = 30000;  // ambil jadwal tiap 30 detik
const unsigned long RECONNECT_INTERVAL      = 3000;   // coba MQTT tiap 3 detik jika putus

// ==========================================
// VARIABEL GLOBAL
// ==========================================
float waterDistance = 0;
float waterLevel    = 0;
bool waterSensorOK  = false;

float vPanel, ampPanel, powerPanel;
float vBattery, ampLoad, powerLoad;
float vTurbin, ampTurbin, powerTurbin;
int batteryPercent = 0;

// Status (JSON string)
String statusTandon     = "{\"status\":\"OFF\",\"result\":\"-\",\"reason\":\"-\"}";
String statusPembersih  = "{\"status\":\"OFF\",\"result\":\"-\",\"reason\":\"-\"}";
String statusPenyiraman = "{\"status\":\"OFF\",\"result\":\"-\",\"reason\":\"-\"}";

String lastStatusTandon = "";
String lastStatusPembersih = "";
String lastStatusPenyiraman = "";

// Mode operasi (String)
String tandonMode      = "MANUAL";   // AUTO | MANUAL | SCHEDULE
String pembersihMode   = "MANUAL";   // MANUAL | SCHEDULE
String penyiramanMode  = "MANUAL";   // MANUAL | REQUEST | SCHEDULE

// Request dari MQTT (boolean)
bool tandonRequest     = false;
bool pembersihRequest  = false;
bool penyiramanRequest = false;

// Untuk deteksi perubahan request / jadwal (edge trigger)
bool lastPembersihRequest = false;
bool schedulePembersihActiveLast = false;

// Flag agar pembersihan hanya dijalankan sekali per trigger
bool pembersihRunning = false;

// State internal untuk histeresis mode AUTO tandon (terpisah dari tandonRequest
// yang dipakai MANUAL/SCHEDULE, supaya tidak saling mengganggu antar mode)
bool tandonAutoOn = false;

// Reconnect non-blocking
unsigned long lastReconnectAttempt = 0;

// ==========================================
// JADWAL (diambil dari Firebase)
// ==========================================
struct JadwalEntry {
  int year = 0, month = 0, day = 0;
  int onHour = 0, onMinute = 0;
  int offHour = 0, offMinute = 0;
};

JadwalEntry jadwalTandon[MAX_JADWAL_ENTRIES];
int jadwalTandonCount = 0;

JadwalEntry jadwalPembersih[MAX_JADWAL_ENTRIES];
int jadwalPembersihCount = 0;

unsigned long lastScheduleFetch = 0;
int scheduleFetchIndex = 0;

ScheduleData scheduleTandon, schedulePembersih, schedulePenyiraman;
unsigned long lastScheduleFetch = 0;

// ==========================================
// WAKTU (NTP)
// ==========================================
void setupTime() {
  // WIB = UTC+7. Ganti 7*3600 sesuai zona waktu lokasi Anda.
  configTime(7 * 3600, 0, "pool.ntp.org", "time.nist.gov");
}

// Mengembalikan true jika waktu sudah tersinkron dan mengisi hour/minute (WIB)
bool getLocalHM(int &hour, int &minute) {
  time_t now = time(nullptr);
  if (now < 1700000000UL) return false;  // belum sinkron NTP (epoch masih kecil)
  struct tm *t = gmtime(&now);            // configTime sudah menambahkan offset WIB
  hour = t->tm_hour;
  minute = t->tm_min;
  return true;
}

bool isWithinJadwalList(JadwalEntry *list, int count) {
  int yy, mo, dd, hh, mm;
  if (!getLocalYMDHM(yy, mo, dd, hh, mm)) return false;  // waktu belum sinkron

  int nowMinutes = hh * 60 + mm;

  for (int i = 0; i < count; i++) {
    if (list[i].year != yy || list[i].month != mo || list[i].day != dd) continue;

    int onM  = list[i].onHour  * 60 + list[i].onMinute;
    int offM = list[i].offHour * 60 + list[i].offMinute;
    if (onM == offM) continue;  // durasi 0 = invalid, lewati

    bool active;
    if (onM < offM) {
      active = (nowMinutes >= onM && nowMinutes < offM);
    } else {
      // Lewat tengah malam, mis. 23:00 - 02:00
      active = (nowMinutes >= onM || nowMinutes < offM);
    }
    if (active) return true;  // ada entri yang cocok -> aktifkan pompa
  }
  return false;  // tidak ada entri untuk hari ini yang cocok jam-nya
}
// bool isWithinSchedule(const ScheduleData &s) {
//   if (!s.enabled) return false;

//   int hh, mm;
//   if (!getLocalHM(hh, mm)) return false;  // jangan aktifkan kalau waktu belum sinkron

//   int nowMinutes = hh * 60 + mm;
//   int onMinutes  = s.onHour * 60 + s.onMinute;
//   int offMinutes = s.offHour * 60 + s.offMinute;

//   if (onMinutes == offMinutes) return false;  // durasi 0 = invalid

//   if (onMinutes < offMinutes) {
//     return nowMinutes >= onMinutes && nowMinutes < offMinutes;
//   } else {
//     // jadwal melewati tengah malam, misal ON 23:00 - OFF 05:00
//     return nowMinutes >= onMinutes || nowMinutes < offMinutes;
//   }
// }

// Ambil satu node jadwal dari Firebase
bool fetchJadwalList(const String &path, JadwalEntry *out, int &countOut, int maxCount) {
  if (WiFi.status() != WL_CONNECTED) return false;

  HTTPClient https;
  if (!https.begin(httpsClient, firebaseUrl(path))) return false;
  https.setTimeout(5000);

  int code = https.GET();
  bool ok = false;

  if (code == HTTP_CODE_OK) {
    String body = https.getString();

    // Ukuran buffer dinaikkan karena sekarang bisa berisi banyak entri.
    DynamicJsonDocument doc(3072);
    DeserializationError err = deserializeJson(doc, body);

    if (!err && doc.is<JsonObject>()) {
      int i = 0;
      for (JsonPair kv : doc.as<JsonObject>()) {
        if (i >= maxCount) break;
        JsonObject entry = kv.value().as<JsonObject>();
        out[i].year      = entry["year"]      | 0;
        out[i].month     = entry["month"]     | 0;
        out[i].day       = entry["day"]       | 0;
        out[i].onHour    = entry["onHour"]    | 0;
        out[i].onMinute  = entry["onMinute"]  | 0;
        out[i].offHour   = entry["offHour"]   | 0;
        out[i].offMinute = entry["offMinute"] | 0;
        i++;
      }
      countOut = i;
      ok = true;
    } else if (!err && doc.isNull()) {
      // Node kosong (belum ada jadwal sama sekali) -> bukan error, cuma 0 entri.
      countOut = 0;
      ok = true;
    }
  }
  https.end();
  return ok;
}
// bool fetchSchedule(const String &path, ScheduleData &out) {
//   if (WiFi.status() != WL_CONNECTED) return false;

//   HTTPClient https;
//   if (!https.begin(httpsClient, firebaseUrl(path))) return false;
//   https.setTimeout(5000);   // batasi maksimal 5 detik blocking, jangan sampai menggantung lama

//   int code = https.GET();
//   bool ok = false;

//   if (code == HTTP_CODE_OK) {
//     String body = https.getString();
//     StaticJsonDocument<256> doc;
//     DeserializationError err = deserializeJson(doc, body);
//     if (!err && !doc.isNull()) {
//       out.enabled   = doc["enabled"]   | false;
//       out.onHour    = doc["onHour"]    | 0;
//       out.onMinute  = doc["onMinute"]  | 0;
//       out.offHour   = doc["offHour"]   | 0;
//       out.offMinute = doc["offMinute"] | 0;
//       ok = true;
//     }
//   }
//   https.end();
//   return ok;
// }

// Round-robin index: memastikan maksimal HANYA 1 panggilan HTTPS blocking per siklus,
// supaya tidak menumpuk 3 request sekaligus dan berisiko memutus koneksi MQTT.
int scheduleFetchIndex = 0;

void updateSemuaJadwal() {
  unsigned long now = millis();
  if (now - lastScheduleFetch < SCHEDULE_FETCH_INTERVAL) return;
  lastScheduleFetch = now;

  struct FetchTarget {
    const char* path;
    JadwalEntry* arr;
    int* countPtr;
    int maxCount;
  };
  FetchTarget targets[2];
  int n = 0;

  if (tandonMode == "SCHEDULE") {
    targets[n++] = { "/jadwal_pompa", jadwalTandon, &jadwalTandonCount, MAX_JADWAL_ENTRIES };
  }
  if (pembersihMode == "SCHEDULE") {
    targets[n++] = { "/jadwal_pembersih", jadwalPembersih, &jadwalPembersihCount, MAX_JADWAL_ENTRIES };
  }

  if (n == 0) return;  // tidak ada device dalam mode SCHEDULE -> skip total

  scheduleFetchIndex = scheduleFetchIndex % n;
  fetchJadwalList(
    targets[scheduleFetchIndex].path,
    targets[scheduleFetchIndex].arr,
    *(targets[scheduleFetchIndex].countPtr),
    targets[scheduleFetchIndex].maxCount
  );
  scheduleFetchIndex++;
}

// ==========================================
// HISTORY (dikirim ke Firebase)
// ==========================================
// statusJson berbentuk {"status":"ON","result":"SUCCESS","reason":"-"}
void kirimHistory(const String &path, const char* device, const String &statusJson) {
  if (WiFi.status() != WL_CONNECTED) return;

  StaticJsonDocument<192> statusDoc;
  if (deserializeJson(statusDoc, statusJson) != DeserializationError::Ok) return;

  StaticJsonDocument<256> doc;
  doc["timestamp"] = (long)time(nullptr);   // detik epoch (0 jika NTP belum sinkron)
  doc["device"]     = device;
  doc["status"]     = statusDoc["status"];
  doc["result"]     = statusDoc["result"];
  doc["reason"]     = statusDoc["reason"];

  String body;
  serializeJson(doc, body);

  HTTPClient https;
  if (!https.begin(httpsClient, firebaseUrl(path))) return;
  https.setTimeout(5000);   // batasi maksimal 5 detik blocking, jangan sampai menggantung lama
  https.addHeader("Content-Type", "application/json");
  https.POST(body);   // POST ke Firebase REST API = push() -> key unik otomatis
  https.end();
}

// Publish status ke MQTT (retained) + catat ke history HANYA jika status berubah
void publishStatus(const char* mqttTopic, String &status, String &lastStatus,
                    const String &historyPath, const char* deviceName) {
  if (status != lastStatus) {
    client.publish(mqttTopic, status.c_str(), true);
    kirimHistory(historyPath, deviceName, status);

    // Catat juga ke /history/alarm khusus jika ditolak (baterai/overload/tandon penuh)
    if (status.indexOf("\"REJECTED\"") >= 0) {
      kirimHistory("/history/alarm", deviceName, status);
    }
    lastStatus = status;
  }
}

// ==========================================
// FUNGSI WATER LEVEL (HC-SR04)
// ==========================================
float readWaterLevel() {
  digitalWrite(TRIG, LOW);
  delayMicroseconds(2);
  digitalWrite(TRIG, HIGH);
  delayMicroseconds(10);
  digitalWrite(TRIG, LOW);

  long duration = pulseIn(ECHO, HIGH, 30000);
  if (duration == 0) return -1;

  float distance = duration * 0.0343 / 2.0;
  return distance;
}

void hitungWaterLevel() {
  waterDistance = readWaterLevel();
  if (waterDistance >= 0) {
    waterLevel = ((TANK_HEIGHT - waterDistance) / TANK_HEIGHT) * 100.0;
    if (waterLevel < 0)   waterLevel = 0;
    if (waterLevel > 100) waterLevel = 100;
    waterSensorOK = true;
  } else {
    waterSensorOK = false;
  }
}

// ==========================================
// PROTEKSI DARURAT - independen dari mode apapun, dipanggil selama proses
// blocking (servo) supaya pompa langsung mati kalau baterai jatuh kritis
// SAAT ITU JUGA, tanpa menunggu loop() utama lanjut lagi.
// ==========================================
void proteksiDarurat() {
  float vb = battery.getBusVoltage_V();
  if (vb < BATTERY_EMPTY) {
    digitalWrite(POMPA_TANDON, LOW);
    digitalWrite(POMPA_PENYIRAMAN, LOW);
    digitalWrite(RELAY_PEMBERSIH, LOW);
  }
}

// ==========================================
// SERVO PANEL (untuk pembersihan) - tetap responsif ke MQTT selama bergerak
// Return false jika proses dihentikan lebih awal karena baterai kritis.
// ==========================================
bool jalankanServo() {
  for (int i = 0; i < 5; i++) {
    if (battery.getBusVoltage_V() < BATTERY_EMPTY) { proteksiDarurat(); return false; }

    panelServo.write(0);
    unsigned long t = millis();
    while (millis() - t < 1000) { client.loop(); proteksiDarurat(); delay(5); }

    if (battery.getBusVoltage_V() < BATTERY_EMPTY) { proteksiDarurat(); return false; }

    panelServo.write(180);
    t = millis();
    while (millis() - t < 1000) { client.loop(); proteksiDarurat(); delay(5); }
  }
  panelServo.write(90);
  return true;
}

// ==========================================
// BACA SENSOR INA219
// ==========================================
void bacaSensor() {
  vPanel    = panel.getBusVoltage_V();
  ampPanel  = panel.getCurrent_mA() / 1000.0;
  powerPanel = panel.getPower_mW() / 1000.0;

  vBattery  = battery.getBusVoltage_V();
  ampLoad   = battery.getCurrent_mA() / 1000.0;
  powerLoad = battery.getPower_mW() / 1000.0;

  vTurbin = turbin.getBusVoltage_V();
  ampTurbin = turbin.getCurrent_mA() / 1000.0;
  powerTurbin = turbin.getPower_mW() / 1000.0;
}

void hitungBatteryPercent() {
  batteryPercent = ((vBattery - BATTERY_EMPTY) / (BATTERY_FULL - BATTERY_EMPTY)) * 100;
  batteryPercent = constrain(batteryPercent, 0, 100);
}

// ==========================================
// KONTROL POMPA (Fungsi Dasar)
// ==========================================
String setPump(uint8_t pin, bool request) {
  if (!request) {
    digitalWrite(pin, LOW);
    return "{\"status\":\"OFF\",\"result\":\"SUCCESS\",\"reason\":\"-\"}";
  }

  // Proteksi baterai rendah
  if (vBattery < BATTERY_EMPTY) {
    digitalWrite(pin, LOW);
    return "{\"status\":\"OFF\",\"result\":\"REJECTED\",\"reason\":\"LOW_BATTERY\"}";
  }
  // Proteksi overload
  if (ampLoad > MAX_LOAD_CURRENT) {
    digitalWrite(pin, LOW);
    return "{\"status\":\"OFF\",\"result\":\"REJECTED\",\"reason\":\"OVERLOAD\"}";
  }

  // Kasus khusus: Pompa Tandon - cek ketinggian air
  if (pin == POMPA_TANDON && waterLevel > 95) {
    digitalWrite(pin, LOW);
    return "{\"status\":\"OFF\",\"result\":\"REJECTED\",\"reason\":\"TANK_FULL\"}";
  }

  digitalWrite(pin, HIGH);
  return "{\"status\":\"ON\",\"result\":\"SUCCESS\",\"reason\":\"-\"}";
}

// ==========================================
// KONTROL OTOMATIS PER KOMPONEN
// ==========================================

// 1. Tandon (mode AUTO, MANUAL, SCHEDULE)
void kontrolTandon() {
  if (tandonMode == "AUTO") {
    // Tentukan status yang DIINGINKAN berdasarkan histeresis level air
    if (waterLevel < 20)       tandonAutoOn = true;
    else if (waterLevel > 95)  tandonAutoOn = false;
    // 20-95%: pertahankan tandonAutoOn dari iterasi sebelumnya (histeresis)

    // setPump() SELALU dipanggil tiap loop selama tandonAutoOn true, sehingga
    // proteksi baterai/overload tetap dicek real-time, bukan cuma di titik ambang
    statusTandon = setPump(POMPA_TANDON, tandonAutoOn);

    // Jika ditolak proteksi, matikan juga state histeresis internal supaya tidak
    // langsung mencoba nyala lagi di loop berikutnya selama masih di rentang <20%
    if (statusTandon.indexOf("\"REJECTED\"") >= 0) {
      tandonAutoOn = false;
    }
  } else if (tandonMode == "MANUAL") {
    statusTandon = setPump(POMPA_TANDON, tandonRequest);
  } else if (tandonMode == "SCHEDULE") {
    tandonRequest = isWithinSchedule(scheduleTandon);
    statusTandon = setPump(POMPA_TANDON, tandonRequest);
  }

  publishStatus(topic_tandon_status, statusTandon, lastStatusTandon,
                "/history/tandon", "tandon");

  if (statusTandon.indexOf("\"REJECTED\"") >= 0) {
    tandonRequest = false;
    client.publish(topic_tandon_set, "OFF", true);
  }
}

// Menjalankan satu siklus pembersihan penuh (dipakai baik oleh trigger MANUAL maupun SCHEDULE)
void jalankanSiklusPembersih() {
  pembersihRunning = true;

  statusPembersih = setPump(RELAY_PEMBERSIH, true);
  if (statusPembersih.indexOf("\"SUCCESS\"") >= 0 && statusPembersih.indexOf("\"ON\"") >= 0) {
    publishStatus(topic_pembersih_status, statusPembersih, lastStatusPembersih,
                  "/history/pembersih", "pembersih");

    bool selesaiNormal = jalankanServo();

    digitalWrite(RELAY_PEMBERSIH, LOW);   // pastikan mati, baik selesai normal maupun diputus darurat
    statusPembersih = selesaiNormal
      ? "{\"status\":\"OFF\",\"result\":\"SUCCESS\",\"reason\":\"-\"}"
      : "{\"status\":\"OFF\",\"result\":\"REJECTED\",\"reason\":\"LOW_BATTERY\"}";
    publishStatus(topic_pembersih_status, statusPembersih, lastStatusPembersih,
                  "/history/pembersih", "pembersih");
  } else {
    // Ditolak (baterai lemah / overload) - tetap catat statusnya
    publishStatus(topic_pembersih_status, statusPembersih, lastStatusPembersih,
                  "/history/pembersih", "pembersih");
  }

  client.publish(topic_pembersih_set, "OFF", true);
  pembersihRequest = false;
  lastPembersihRequest = false;
  pembersihRunning = false;
}

// 2. Pembersih (mode MANUAL, SCHEDULE)
void kontrolPembersih() {
  if (pembersihMode == "MANUAL") {
    if (pembersihRequest && !lastPembersihRequest && !pembersihRunning) {
      jalankanSiklusPembersih();
    }
    lastPembersihRequest = pembersihRequest;

  } else if (pembersihMode == "SCHEDULE") {
    bool active = isWithinSchedule(schedulePembersih);
    if (active && !schedulePembersihActiveLast && !pembersihRunning) {
      jalankanSiklusPembersih();
    }
    schedulePembersihActiveLast = active;
  }
}

// 3. Penyiraman (mode MANUAL, REQUEST, SCHEDULE)
void kontrolPenyiraman() {
  if (penyiramanMode == "MANUAL") {
    statusPenyiraman = setPump(POMPA_PENYIRAMAN, penyiramanRequest);

  } else if (penyiramanMode == "REQUEST") {
    // TODO: menerima pesan dari ESP greenhouse
    statusPenyiraman = setPump(POMPA_PENYIRAMAN, penyiramanRequest);

  } else {
    // Fallback keamanan.
    statusPenyiraman = setPump(POMPA_PENYIRAMAN, false);
  }

  publishStatus(topic_penyiraman_status, statusPenyiraman, lastStatusPenyiraman,
                "/history/penyiraman", "penyiraman");

  if (statusPenyiraman.indexOf("\"REJECTED\"") >= 0) {
    penyiramanRequest = false;
    client.publish(topic_penyiraman_set, "OFF", true);
  }
}

// ==========================================
// MQTT CALLBACK
// ==========================================
void callback(char* topic, byte* payload, unsigned int length) {
  String message = "";
  for (unsigned int i = 0; i < length; i++) {
    message += (char)payload[i];
  }

  String t = String(topic);

  if (t == topic_tandon_set) {
    tandonRequest = (message == "ON");
  } else if (t == topic_tandon_mode) {
    if (message == "AUTO" || message == "MANUAL" || message == "SCHEDULE") {
      tandonMode = message;
    }
  } else if (t == topic_pembersih_set) {
    pembersihRequest = (message == "ON");
  } else if (t == topic_pembersih_mode) {
    if (message == "MANUAL" || message == "SCHEDULE") {
      pembersihMode = message;
    }
  } else if (t == topic_penyiraman_set) {
    penyiramanRequest = (message == "ON");
  } else if (t == topic_penyiraman_mode) {
    if (message == "MANUAL" || message == "REQUEST" ) {
      penyiramanMode = message;
    }
  }
}

// ==========================================
// REKONEKSI MQTT (non-blocking, dicoba tiap RECONNECT_INTERVAL)
// ==========================================
void reconnect() {
  unsigned long now = millis();
  if (now - lastReconnectAttempt < RECONNECT_INTERVAL) return;
  lastReconnectAttempt = now;

  if (client.connect("ESP_MONITORING_12V")) {
    client.subscribe(topic_tandon_set);
    client.subscribe(topic_tandon_mode);
    client.subscribe(topic_pembersih_set);
    client.subscribe(topic_pembersih_mode);
    client.subscribe(topic_penyiraman_set);
    client.subscribe(topic_penyiraman_mode);

    client.publish(topic_tandon_status, statusTandon.c_str(), true);
    client.publish(topic_tandon_mode, tandonMode.c_str(), true);
    client.publish(topic_pembersih_status, statusPembersih.c_str(), true);
    client.publish(topic_pembersih_mode, pembersihMode.c_str(), true);
    client.publish(topic_penyiraman_status, statusPenyiraman.c_str(), true);
    client.publish(topic_penyiraman_mode, penyiramanMode.c_str(), true);
  }
}

// ==========================================
// SETUP
// ==========================================
void setup() {
  Serial.begin(115200);

  pinMode(TRIG, OUTPUT);
  pinMode(ECHO, INPUT);
  pinMode(POMPA_TANDON, OUTPUT);
  pinMode(POMPA_PENYIRAMAN, OUTPUT);
  pinMode(RELAY_PEMBERSIH, OUTPUT);
  digitalWrite(POMPA_TANDON, LOW);
  digitalWrite(POMPA_PENYIRAMAN, LOW);
  digitalWrite(RELAY_PEMBERSIH, LOW);

  panelServo.attach(PIN_SERVO);
  panelServo.write(90);

  if (!panel.begin())   Serial.println("Panel INA219 not found!");
  if (!battery.begin()) Serial.println("Battery INA219 not found!");
  if (!turbin.begin())  Serial.println("Turbin INA219 not found!");

  WiFiManager wm;
  wm.autoConnect("ESP-PanelMonitoring");

  // TLS untuk request ke Firebase - setInsecure() = skip validasi sertifikat (cukup utk testing)
  httpsClient.setInsecure();
  httpsClient.setBufferSizes(1024, 1024);   // kurangi pemakaian RAM dibanding default 16KB

  setupTime();   // sinkronisasi NTP untuk kebutuhan jadwal

  // Keepalive dinaikkan dari default 15s -> 60s: memberi toleransi lebih besar terhadap
  // panggilan HTTPS ke Firebase yang sifatnya blocking, supaya broker tidak menganggap
  // ESP mati padahal cuma sedang menunggu respons Firebase.
  client.setKeepAlive(60);
  client.setServer(mqtt_server, 1883);
  client.setCallback(callback);
}

// ==========================================
// LOOP UTAMA
// ==========================================
void loop() {
  if (!client.connected()) {
    reconnect();
  }
  client.loop();

  bacaSensor();
  hitungWaterLevel();
  hitungBatteryPercent();

  updateSemuaJadwal();   // ambil jadwal terbaru dari Firebase (rate-limited 30s)

  kontrolTandon();
  kontrolPembersih();
  kontrolPenyiraman();

  String payload = "{";
  payload += "\"vPanel\":" + String(vPanel, 2) + ",";
  payload += "\"vBattery\":" + String(vBattery, 2) + ",";
  payload += "\"vTurbin\":" + String(vTurbin, 2) + ",";
  payload += "\"iPanel\":" + String(ampPanel, 3) + ",";
  payload += "\"iTurbin\":" + String(ampTurbin, 3) + ",";
  payload += "\"iLoad\":" + String(ampLoad, 3) + ",";
  payload += "\"pPanel\":" + String(powerPanel, 2) + ",";
  payload += "\"pLoad\":" + String(powerLoad, 2) + ",";
  payload += "\"pTurbin\":" + String(powerTurbin, 2) + ",";
  payload += "\"waterLevel\":" + String(waterLevel, 1) + ",";
  payload += "\"batteryPercent\":" + String(batteryPercent);
  payload += "}";
  client.publish(topic_data, payload.c_str(), true);

  delay(2000);
}
