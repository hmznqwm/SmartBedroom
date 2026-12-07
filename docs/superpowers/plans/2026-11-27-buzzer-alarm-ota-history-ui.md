# Buzzer Wake-Up Alarm, Dual OTA, and History Tab Redesign Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Add a GPIO 27 wake-up alarm buzzer (configurable via the Flutter mobile app with automatic phone clock sync), strengthen ESP32 OTA (`ArduinoOTA` + Web `/update`), and redesign the Flutter `HistoryTab` into a clean technical instrument layout without emojis, gradients, or circular dot indicators.

**Architecture:** The ESP32 firmware stores the wake-up schedule (`enabled`, `hour`, `minute`) in NVS (`Preferences`) and maintains local time-of-day from phone HTTP sync (`now_h`, `now_m`, `now_s`) using `millis()` arithmetic. Non-blocking `tone()` drives the GPIO 27 buzzer, while `ArduinoOTA` and `HTTPUpdateServer` (`/update`) provide dual wireless upload paths. The Flutter app syncs local clock time on connection, exposes an `AlarmControlCard` on `MonitoringTab`, and renders `HistoryTab` using flat rectangular geometry, vertical edge bars, tabular numbers, and a responsive 2-column metric grid.

**Tech Stack:** Arduino ESP32 Core 3.3.13 (`WiFi`, `WebServer`, `ArduinoOTA`, `HTTPUpdateServer`, `Preferences`), Flutter SDK (Material 3, `http`, `flutter_test`).

## Global Constraints
- `diagram.json` and MQTT broker schema remain untouched.
- Existing REST API fields in `GET /data` and existing endpoints (`/on`, `/off`, `/auto`, `/manual`, `/lamp_on`, `/lamp_off`) stay backwards-compatible.
- `HistoryTab` must have zero emojis, zero gradients, and zero circular indicator dots, and must pass `history_tab_test.dart` (including 300x640 viewport at `textScaler: 1.8`).

## Review Focus
- Integer divide-by-zero in `ArduinoOTA.onProgress` when `total < 100` -> guard with `total > 0`.
- Actuators (`FAN_PIN`, `LAMP_PIN`, `BUZZER_PIN`) left ON during OTA flash/reboot -> turn all off in `ArduinoOTA.onStart`.
- Alarm re-triggering repeatedly inside the same minute after `/alarm_stop` -> track `lastTriggeredTotalMin`.
- Clock rollover or missing sync -> track `clockSynced` and handle unsigned `millis()` subtraction.
- HistoryTab overflow on 300px wide screen with 1.8x text scaling -> switch 2-column metric grid to 1-column when width/textScale is tight.

---

### Task 1: ESP32 Firmware Buzzer Alarm & Dual OTA
**Files:**
- Modify: `SmartSleepDetectorWokwi.ino`

- [ ] Add `BUZZER_PIN` (GPIO 27), `Preferences`, and `HTTPUpdateServer` (`/update`).
- [ ] Fix `ArduinoOTA.onProgress` divide-by-zero and turn off actuators in `ArduinoOTA.onStart`.
- [ ] Implement non-blocking `millis()` buzzer state machine (startup chirp + wake-up alarm pattern with 5-minute auto-timeout).
- [ ] Add `/alarm_set`, `/alarm_stop`, `/time_sync`, `/buzzer_test`, and extend `/data` JSON with alarm/clock fields.
- [ ] Compile via `arduino-cli.exe compile --fqbn esp32:esp32:esp32doit-devkit-v1 --output-dir build .` and verify exit code 0.

### Task 2: Flutter Telemetry Model & Alarm Control UI (TDD)
**Files:**
- Modify: `mobile/lib/data/models/sleep_telemetry.dart`
- Modify: `mobile/lib/ui/screens/monitoring_tab.dart`
- Modify: `mobile/lib/ui/screens/sleep_monitor_screen.dart`
- Create: `mobile/lib/ui/widgets/alarm_control_card.dart`
- Create: `mobile/test/alarm_control_card_test.dart`

- [ ] Write failing unit/widget tests for `SleepTelemetryData` alarm JSON parsing and `AlarmControlCard` interactions (toggle, time display, stop button when ringing).
- [ ] Run `flutter test test/alarm_control_card_test.dart` and verify failure.
- [ ] Implement alarm fields in `SleepTelemetryData`, `AlarmControlCard`, and time-sync + alarm commands in `SleepMonitorScreen` / `MonitoringTab`.
- [ ] Run `flutter test test/alarm_control_card_test.dart` and verify pass.

### Task 3: Redesign HistoryTab (TDD)
**Files:**
- Modify: `mobile/lib/ui/screens/history_tab.dart`
- Modify: `mobile/test/history_tab_test.dart`

- [ ] Expand `history_tab_test.dart` to test empty state, unscored state, and metric grid layout alongside the existing 300x640 `textScaler: 1.8` test.
- [ ] Run `flutter test test/history_tab_test.dart` to verify baseline/new assertions.
- [ ] Redesign `history_tab.dart` with flat technical instrument aesthetic (left vertical status bars, tabular numbers, solid progress bar, 3-column summary strip, responsive 2-column metric grid, flat rectangular tags; no emojis, no gradients, no circular dots).
- [ ] Run full `flutter test` suite and `flutter analyze`, plus final `arduino-cli` build check.
