# NUVIA – Smart Mattress App (Flutter)

Royal-blue "night sky" design: glowing full moon, drifting clouds, Poppins
type, rounded periwinkle cards and an illustrated sleeper on the mattress.
Every number on screen comes from the five sensors inside the mattress.

| Sensor | Bus | What the app shows |
|---|---|---|
| **ADXL355** accelerometer | SPI | Raw X/Y/Z acceleration (50 Hz), **heart rate (BCG)**, breathing rate, body movement (RMS) |
| **FSR** force sensors | ADC | Load per zone (bar chart), total load, occupancy, left/right balance, bed exits |
| **INMP441** microphone | I²S | Sound level (dB), snoring, coughing |
| **SHT31** | I²C | Temperature, humidity |
| **SGP30** | I²C | TVOC (ppb), eCO₂ (ppm) |

There's no ECG trace, pressure heatmap, radar or pillow anywhere in the app.

## Run in VS Code

```bash
cd nuvia
flutter create --project-name nuvia --platforms android,ios .
flutter pub get
flutter run          # or press F5 in VS Code
```

Flutter 3.27+ is required. Fonts download on first launch, so the device needs
internet. There is no demo account: tap **Create account** and register with
any email address. Accounts are static (kept in memory), so after a full app
restart you create the account again until the backend is connected.

## Account types

On the first sign-up step pick **I sleep on NUVIA** or **I'm a doctor**.

| | User (sleeper) | Doctor |
|---|---|---|
| Sign-up | email + password → profile → mode → height/weight + consent | email + password only (one screen) |
| Lands on | Home (or mattress pairing after sign-up) | Doctor dashboard |
| Own sleep data | yes | **no** — only what patients share |
| Modes | picks one at sign-up (any except Doctor); can switch later from Profile, the Modes tab or a mode's space (`/modes/change`). `AuthService.setMode` saves it to the account and refuses Doctor | Doctor only (can't switch) |
| Mattresses | pairs as many as needed | none |

The rules are enforced in three places: `guardRoute` in
`core/navigation/app_router.dart` (which screens a role may open),
`AuthService.setMode` (which modes it may switch to) and the screens themselves.
The backend must check the same rules.

- Password fields block copy, cut and paste.
- The phone field accepts digits only; the country code of the chosen
  nationality is shown as a fixed prefix and added when saving.
- Devices and the active mode are saved per account, so two people signing
  in on one phone don't see each other's data.

## Screens

- **Home**: welcome header, animated sleeper scene (the blanket breathes at the
  ADXL355 breathing rate, the heart beats at the ADXL355 heart rate, and the
  sensor nodes in the mattress pulse), bed time / alarm toggles, mode card,
  5 live sensor tiles with sparklines, tonight's counters.
- **Live**: pick a sensor and see its live charts (last 60 s) plus last night's
  chart. Gauges for temperature, humidity (animated water) and air quality.
- **History**: score ring, estimated sleep timeline, then one chart card per
  sensor for the selected night. Week and month views and a calendar.
  The share button exports a real **CSV** (last night / 7 / 30 days), either
  one row per night or every 10 minutes (raw sensor values): a table preview,
  then Copy or Save / Share (a download on the web, the share sheet on phones).
  **Send to doctor** (asks for consent if "Share with my doctor" is off) puts
  the report on the doctor dashboard under "Reports from patients".
  Profile → Download my data exports every session as CSV.
- **Modes**: sleep calendar, program toggles (bed time, alarm, auto-track via
  FSR, smart wake via ADXL355), the 9 modes and mode detail.
- **AI**: summary, baseline chart, Guardians showing which sensors they use,
  recommendations, plan, journal, and alerts with per-sensor evidence.
- **Setup** (no radar): enter the mattress code → Wi-Fi → live self-test of
  all 5 sensors → done.
- **Doctor dashboard**: overview, patients and alerts. No "my sleep" button.
  Reports sent by sleepers appear at the top of the overview; each patient's
  export sheet has a real "Raw nightly data (CSV)".

### Report API (backend to-do)

"Send to doctor" builds one request from the recorded nights
(`reportRequestBody` in `core/api/shared_reports.dart`). With
`useMockData = false` it is sent as `POST /reports`:

```json
{
  "patient": {"name": "Mona Adel", "email": "mona@example.com"},
  "range": "Last 7 days",
  "summary": {"nights": 7, "from": "2026-11-28", "to": "2026-12-04",
              "avg_score": 92, "avg_sleep_min": 439, "avg_efficiency_pct": 95,
              "avg_hr_bpm": 61, "avg_breathing_rpm": 15.0,
              "total_snore_events": 140, "total_cough_events": 21, "total_bed_exits": 9},
  "nights": [{"date": "2026-12-04", "score": 92, "bedtime": "23:20", "...": "..."}],
  "csv": "date,score,...\r\n2026-12-04,92,..."
}
```

`nights` uses exactly the CSV columns, so the file and the request always
match. While mock data is on, sent reports live in memory and appear on the
dashboard of a doctor who signs in on the same phone.

## Module ownership

| Member | Folder |
|---|---|
| 1 | `features/user_management/`: splash, onboarding, login, register, setup, profile |
| 2 | `features/live_monitoring/`: home + live sensor charts |
| 3 | `features/sleep_analytics/`: history and reports |
| 4 | `features/personalization/`: sleep program and modes |
| 5 | `features/ai_guardians/`: insights, guardians, alerts |

Shared code is in `core/`: theme, night-sky background, mattress scene,
sensor charts and models.

## Configure your FSR layout

Edit one list in `lib/core/models/sensor_packet.dart`:

```dart
const kFsrZones = ['Upper left', 'Upper right', 'Lower left', 'Lower right'];
```

All FSR charts adapt to the number of zones. Even indexes count as left and
odd indexes as right in the balance gauge.

## Connecting the real ESP32

`MockSensorService` produces data in exactly this shape. Replace its two
streams with WebSocket streams:

**1 Hz packet** → `SensorPacket.fromJson`

```json
{
  "timestamp": "2026-11-27T02:14:05Z",
  "adxl355": { "heart_rate": 61.8, "respiration_rate": 15.2, "movement": 0.06, "rms_mg": 3.9 },
  "fsr":     { "load_kg": [14.1, 16.3, 11.2, 12.4], "occupied": true, "bed_exits": 0 },
  "inmp441": { "db": 34.5, "snoring": false, "snore_count": 12, "cough_count": 1 },
  "sht31":   { "temperature": 23.1, "humidity": 47.2 },
  "sgp30":   { "tvoc": 142, "eco2": 618 },
  "rssi": -54
}
```

**Raw ADXL355** (for the live acceleration chart): batches of
`{"x": mg, "y": mg, "z": mg}` with gravity removed, 50 Hz (e.g. 5 samples
every 100 ms) → `List<Accel>`.

If you use an SGP40/41 instead of the SGP30, change the TVOC/eCO₂ labels to
"VOC index" in `sensor_chart.dart` and `live_sensors_screen.dart`.
