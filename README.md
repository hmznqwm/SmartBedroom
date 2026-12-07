# SmartBedroom — IoT Sleep Comfort & Room Monitoring System

Sistem monitoring kondisi kamar tidur dan deteksi kenyamanan tidur berbasis **ESP32**, **Wokwi Simulation**, **Relay & Buzzer Automation**, serta **Aplikasi Remote Mobile (Flutter)** yang terhubung melalui **MQTT Broker & HTTP REST API**.

---

## Pratinjau Sistem & Skematik Wokwi

### Skematik Wiring Wokwi (`diagram.json`)
![SmartBedroom Wokwi Wiring Schematic](docs/wokwi-diagram.svg)

### Simulasi Kamar & Desain Enclosure 3D (`Box/renders/`)
| Simulasi Penempatan Kamar | Desain Enclosure 3D |
|---|---|
| ![Simulasi Kamar](Box/renders/bedroom_simulation_japandi.png) | ![Enclosure Isometric](Box/renders/render_01_hero_isometric.png) |

---

## Alur Kerja Sistem

```mermaid
flowchart LR
    subgraph Sensors["1. Sensor Kamar (Input)"]
        DHT["DHT22 (GPIO 4)<br/>Suhu & Kelembapan"]
        PIR["PIR HC-SR501 (GPIO 13)<br/>Gerakan Tidur"]
        MQ["MQ-135 (GPIO 34)<br/>Kualitas Udara / Gas"]
        FC["FC-04 (GPIO 35)<br/>Kebisingan Suara"]
    end

    subgraph MCU["2. ESP32 DevKit V1 (SmartBedroom.ino)"]
        CALC["Hitung Indeks Kenyamanan (0-100)<br/>45% Gerak · 20% Suara · 15% Suhu<br/>10% Kelembapan · 10% Gas"]
        CTRL["Kontrol Otomatis & Manual<br/>Mode Kipas: Off / On / Auto"]
    end

    subgraph Actuators["3. Aktuator Kamar (Output)"]
        FAN["Relay + Kipas (GPIO 25)"]
        LAMP["Lampu Kamar (GPIO 26)"]
        BUZZ["Buzzer Alarm (GPIO 27)"]
    end

    subgraph Cloud["4. Komunikasi & Aplikasi"]
        MQTT["MQTT Broker (HiveMQ)<br/>smartsleep/telemetry & command"]
        HTTP["HTTP REST API Lokal<br/>/data, /on, /off, /auto, /lamp_on"]
        APP["Aplikasi Remote Flutter (mobile/)<br/>Dashboard, Grafik & Kontrol Jarak Jauh"]
        RUST["Cloud Backend (Rust + Axum)<br/>hmznqwm/smartbedroom-backend"]
    end

    DHT & PIR & MQ & FC --> CALC --> CTRL
    CTRL --> FAN & LAMP & BUZZ
    CALC <--> MQTT <--> APP
    CALC <--> HTTP <--> APP
    CALC --> RUST
```

---

## Daftar Komponen & Pinout Wiring

| No | Komponen | Part Wokwi (`diagram.json`) | Pin ESP32 | Tegangan | Fungsi |
|---|---|---|---|---|---|
| 1 | **ESP32 DevKit V1** | `wokwi-esp32-devkit-v1` | — | 5V / 3.3V | Mikrokontroler utama & WiFi/MQTT/HTTP server |
| 2 | **DHT22** | `wokwi-dht22` | `GPIO 4` (`D4`) | 3.3V | Membaca suhu (°C) dan kelembapan kamar (% RH) |
| 3 | **PIR HC-SR501** | `wokwi-pir-motion-sensor` | `GPIO 13` (`D13`) | 5V | Mendeteksi gerakan tidur per menit |
| 4 | **MQ-135 (Gas Sensor)** | `wokwi-gas-sensor` | `GPIO 34` (`D34`) | 5V | Memantau kualitas udara & kadar gas kamar |
| 5 | **FC-04 (Sound Sensor)** | `wokwi-slide-switch` (simulasi) | `GPIO 35` (`D35`) | 3.3V | Mendeteksi tingkat kebisingan suara |
| 6 | **Relay + LED Indikator** | `wokwi-relay-module` + `led1` | `GPIO 25` (`D25`) | 5V | Mengendalikan kipas pendingin kamar |
| 7 | **Lampu Kamar** | `wokwi-led` (`led2`) | `GPIO 26` (`D26`) | 3.3V | Kontrol lampu kamar tidur |
| 8 | **Buzzer Alarm** | `wokwi-buzzer` (`bz1`) | `GPIO 27` (`D27`) | 3.3V | Peringatan suara saat kondisi kamar tidak nyaman |

---

## Logika Kenyamanan & Otomasi

Firmware `SmartBedroom.ino` menghitung **Indeks Kenyamanan Tidur (0–100)** secara real-time dengan pembobotan:
- **45%** Stabilitas Gerakan (`HC-SR501`)
- **20%** Ketenangan Suara (`FC-04`)
- **15%** Suhu Ruangan (`DHT22`)
- **10%** Kelembapan Udara (`DHT22`)
- **10%** Kualitas Udara / Gas (`MQ-135`)

Mode kontrol kipas berganti **Off → On → Otomatis → Off**. Pada mode **Otomatis**, kipas aktif jika salah satu kondisi terpenuhi:
- Suhu **> 27 °C**
- Kelembapan **> 60% RH**
- Estimasi respons gas **> 100** (setelah jeda pemanasan sensor)
- Gerakan **≥ 3 kali/menit** saat suhu **≥ 25,9 °C**

Kipas otomatis mati saat suhu **≤ 25,8 °C**, kelembapan **≤ 50% RH**, dan gas **≤ 100**. Detail ambang batas tersedia di [Spesifikasi Monitoring](Spesifikasi%20Monitoring.pdf).

---

## Komunikasi IoT (MQTT & HTTP REST API)

1. **MQTT Broker (`broker.hivemq.com:1883`)**
   - Topik Telemetri: `smartsleep/telemetry`
   - Topik Perintah: `smartsleep/command`
   - Memungkinkan monitoring & kendali jarak jauh dari aplikasi mobile tanpa perlu IP statis.
2. **HTTP REST API Lokal (Port 80)**
   - `GET /data` — Telemetri JSON lengkap
   - `GET /on` / `GET /off` / `GET /auto` / `GET /manual` — Kontrol kipas
   - `GET /lamp_on` / `GET /lamp_off` — Kontrol lampu kamar
3. **Cloud Backend (Rust + Axum)**
   - Terintegrasi dengan backend penyimpanan histori & sinkronisasi Google Sheets di [`hmznqwm/smartbedroom-backend`](https://github.com/hmznqwm/smartbedroom-backend).

---

## Struktur Repository

```text
SmartBedroom/
├── SmartBedroom.ino              # Firmware utama ESP32 (Arduino C++)
├── diagram.json                  # Skematik rangkaian & wiring Wokwi
├── wokwi.toml                    # Konfigurasi simulasi Wokwi
├── libraries.txt                 # Daftar library Arduino/Wokwi
├── Spesifikasi Monitoring.pdf    # Dokumentasi ambang batas & perhitungan
├── docs/
│   ├── wokwi-diagram.svg         # Diagram skematik hardware Wokwi
│   ├── google_apps_script_gsheet.gs
│   └── Rekap_Uji_Coba_SmartBedroom_5_Hari.csv
├── Box/                          # Desain enclosure 3D Blender & hasil render
│   └── renders/
└── mobile/                       # Aplikasi Remote Flutter (Android/iOS/Web)
    ├── lib/
    └── assets/logo/
```

---

## Cara Menjalankan

### 1. Simulasi di Wokwi
1. Buka [Wokwi ESP32 Simulator](https://wokwi.com/projects/new/esp32) atau ekstensi Wokwi di VS Code / Antigravity IDE.
2. Gunakan `diagram.json`, `SmartBedroom.ino`, dan `libraries.txt` dari repository ini.
3. Jalankan simulasi (**Play**) dan pantau output telemetri di Serial Monitor.

### 2. Menjalankan Aplikasi Mobile Remote (Flutter)
```bash
cd mobile
flutter pub get
flutter run
```
Atur alamat IP ESP32 atau topik MQTT melalui menu pengaturan di pojok kanan atas aplikasi.
