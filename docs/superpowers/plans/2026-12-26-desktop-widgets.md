# Masaüstü Widget Geliştirme Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Mevcut 5 masaüstü widget'ını ortak kart sistemi, görünüm ayarları, etkileşimli kontroller ve zenginleştirilmiş canlı verilerle yükseltmek.

**Architecture:** `DeskCard` ortak stil/saydamlık/tıklama kabuğu olarak genişletilir; `SettingsState`, `I18n` ve `Settings.qml` üzerinden yapılandırılır. `SystemInfo` ve `WeatherState` servisleri mevcut süreçlerini yeniden kullanarak sıcaklık, geçmiş ve saatlik tahmin üretir; ardından 5 widget tek tek bu altyapıya geçirilir.

**Tech Stack:** Quickshell (Qt6/QML, `QtQuick`, `QtQuick.Layouts`, `Qt5Compat.GraphicalEffects`, `Quickshell.Wayland`, `Quickshell.Services.Mpris`), Linux `/sys/class/thermal` & `hwmon`, `wttr.in` JSON API.

**Spec:** `docs/superpowers/specs/2026-12-26-desktop-widgets-design.md`

## Global Constraints

- Tüm boyut, boşluk ve font büyüklükleri `SettingsState.scaleFactor` ile ölçeklenir.
- Metin renkleri sabit `#F5F5F5` yerine `Colors.foreground` / `Colors.foregroundMuted` / `Colors.accent` kullanır.
- Tüm yeni kullanıcı metinleri `services/I18n.qml` içinde hem `tr` hem `en` için tanımlanır.
- Yeni ayarlar `SettingsState.persistedKeys` dizisine eklenir ve `SettingsState.save()` ile diske yazılır.
- Kart tıklamasıyla tam panel açılırken önce `PopupManager.closeAllExcept("<name>")` çağrılır.

## Review Focus

- `DeskCard` tıklama alanı, kart içindeki butonların / seek bar'ın tıklamasını yutmamalı (iç `MouseArea` `z` sırası üstte kalmalı).
- `SystemInfo.cpuTempC` sıcaklık sensörü olmayan ya da okunamayan sistemlerde `-1` kalmalı ve UI rozetini gizlemeli (NaN veya `0°C` göstermemeli).
- `WeatherState.hourlyForecast` gece yarısına yakın saatlerde `data.weather[0]` + `data.weather[1]` birleştirerek 4 dilimi doldurmalı; eksik JSON alanında hata vermeden boş dizi dönmeli.
- `Sparkline` 0 veya 1 elemanlı dizide `Canvas` çiziminde `NaN` veya sıfıra bölme üretmemeli.
- `ClockWidget` `DeskCard`'a taşındığında `isAnalog` / dijital geçişinde `DesktopLayout` yüksekliği doğru güncellenmeli ve diğer kartlarla çakışmamalı.

---

### Task 1: Ayarlar, I18n ve Ortak `DeskCard` Altyapısı

**Files:**
- Modify: `services/SettingsState.qml`
- Modify: `services/I18n.qml`
- Modify: `modules/settings/Settings.qml`
- Modify: `modules/deskwidgets/DeskCard.qml`

**Interfaces:**
- Consumes: `Colors`, `DesktopLayout`, `SettingsState.scaleFactor`
- Produces:
  - `SettingsState.desktopWidgetOpacity: int` (default `82`, range `20..100`)
  - `SettingsState.desktopWidgetStyle: string` (default `"card"`, values `"card" | "glass" | "minimal"`)
  - `DeskCard`: properties `clickable: bool` (default `false`), `accentTopBar: bool` (default `true`), `readonly property real s: SettingsState.scaleFactor`, signal `clicked()`

- [ ] **Step 1: `SettingsState.qml` içine yeni ayarları ekle**

`SettingsState.qml` içinde `// ---- Masaüstü widget'ları ----` bölümüne `property int desktopWidgetOpacity: 82` ve `property string desktopWidgetStyle: "card"` ekle; her iki anahtarı `persistedKeys` dizisine dahil et.

- [ ] **Step 2: `I18n.qml` içine yeni `tr` ve `en` çeviri anahtarlarını ekle**

Eklenen anahtarlar: `deskWidgetAppearance`, `deskWidgetStyle`, `styleCard`, `styleGlass`, `styleMinimal`, `deskWidgetOpacity`, `backToToday`, `highShort`, `lowShort`.

- [ ] **Step 3: `Settings.qml` Masaüstü sekmesine stil ve saydamlık kontrollerini ekle**

`settingsWindow` seçeneklerine `deskWidgetStyleOptions` (`card`, `glass`, `minimal`) ekle. `tab === "desktop"` bölümünde `SectionTitle` altına `ChoiceRow` (`desktopWidgetStyle`), `StepperRow` (`desktopWidgetOpacity`, 20–100, adım 5, `"%"`) ve `Divider {}` ekle.

- [ ] **Step 4: `DeskCard.qml` bileşenini 3 stil, üst vurgu çizgisi ve `clickable` desteğiyle güncelle**

`card` / `glass` / `minimal` arka plan ve kenarlık kurallarını `SettingsState.desktopWidgetStyle` ve `SettingsState.desktopWidgetOpacity` değerlerine bağla. `cardBg` içinde `z: 0` seviyesinde `MouseArea` (`enabled: win.clickable`, `hoverEnabled: win.clickable`, `onClicked: win.clicked()`), `z: 1` seviyesinde `body` `ColumnLayout` ve `accentTopBar && style !== "minimal"` koşuluyla üst ince vurgu çizgisi ekle.

- [ ] **Step 5: Quickshell sözdizimi ve canlı yükleme kontrolü yap, commit at**

Run: `quickshell -c myconfig --help >/dev/null` ve canlı oturum log kontrolü (hata yok).
Commit: `feat(deskwidgets): add card styles, opacity setting, and clickable DeskCard`

---

### Task 2: Servis Verileri (`SystemInfo` Sıcaklık + Geçmiş, `WeatherState` Min/Max + Saatlik Tahmin)

**Files:**
- Modify: `services/SystemInfo.qml`
- Modify: `services/WeatherState.qml`

**Interfaces:**
- Consumes: `/proc/stat`, `/proc/meminfo`, `/sys/class/thermal`, `/sys/class/hwmon`, `wttr.in/?format=j1`
- Produces:
  - `SystemInfo.cpuTempC: real` (default `-1`, °C cinsinden tamsayıya yuvarlanmış veya sensör yoksa `-1`)
  - `SystemInfo.cpuHistory: var` (`real[]`, en fazla 24 örnek, `0..1`)
  - `SystemInfo.memHistory: var` (`real[]`, en fazla 24 örnek, `0..1`)
  - `WeatherState.minTempC: real`, `WeatherState.maxTempC: real`, `WeatherState.hasForecast: bool`
  - `WeatherState.hourlyForecast: var` (en fazla 4 elemanlı `[{ timeLabel: string, tempC: real, icon: string }]`)

- [ ] **Step 1: `SystemInfo.qml` içine `cpuTempC`, `cpuHistory`, `memHistory` ekle**

`quickProc` komutuna CPU sıcaklık okuması (`x86_pkg_temp` / `TCPU` / `k10temp` / `coretemp` sırayla kontrol eden tek satırlık `sh` bloğu, `TEMP <milliC>` çıktısı) ekle. `onStreamFinished` içinde `cpuTempC` güncelle ve `cpuHistory` / `memHistory` dizilerine yeni örnek ekleyip 24 elemanla sınırla (yeni dizi atayarak sinyal tetikle).

- [ ] **Step 2: `WeatherState.qml` içine `minTempC`, `maxTempC`, `hasForecast`, `hourlyForecast` ekle**

`fetchProc` `onStreamFinished` içinde `data.weather[0]` mevcutsa `minTempC`, `maxTempC` ve `hasForecast = true` ata. `data.weather[0].hourly` ve varsa `data.weather[1].hourly` dilimlerinden mevcut saatten sonraki 4 dilimi `{ timeLabel: HH + ":00", tempC: parseFloat(h.tempC), icon: root.mapIcon(h.weatherCode) }` biçiminde `hourlyForecast` olarak üret.

- [ ] **Step 3: Sıcaklık komutunu ve `wttr.in` parse mantığını terminalde doğrula, commit at**

Run: `sh -c '<temp probe>'` -> geçerli `TEMP <sayi>` çıktısı.
Commit: `feat(services): add CPU temp/history and weather forecast data`

---

### Task 3: `Sparkline.qml` ve `SystemWidget.qml` Yükseltmesi

**Files:**
- Create: `modules/deskwidgets/Sparkline.qml`
- Modify: `modules/deskwidgets/SystemWidget.qml`

**Interfaces:**
- Consumes: `DeskCard`, `SystemInfo` (`cpuUsage`, `memUsage`, `diskUsage`, `cpuTempC`, `cpuHistory`, `memHistory`, `uptime`, `togglePanel`), `PopupManager`
- Produces: `Sparkline` (`values: var`, `lineColor: color`, `fillOpacity: real`)

- [ ] **Step 1: `modules/deskwidgets/Sparkline.qml` bileşenini oluştur**

`Canvas` tabanlı hafif çizgi grafik; `values` değiştiğinde `requestPaint()` çağırır. `values.length < 2` ise çizim yapmadan çıkar. `0..1` aralığını grafik yüksekliğine ölçekler, alt dolguyu `fillOpacity` ile ve üst çizgiyi `lineColor` ile çizer.

- [ ] **Step 2: `SystemWidget.qml` bileşenini güncelle**

`DeskCard` üzerinde `clickable: true`, `onClicked: { PopupManager.closeAllExcept("sysmon"); SystemInfo.togglePanel() }` ekle. Başlık satırına `SystemInfo.cpuTempC > 0` iken görünen sıcaklık rozeti ekle (≥85°C `Colors.danger`, ≥75°C `Colors.warning`, altı `Colors.accent`). `UsageRow` içine opsiyonel `history: []` desteği ekle ve CPU/RAM satırlarında `Sparkline` göster. Tüm `#F5F5F5` kullanımlarını `Colors.foreground` yap.

- [ ] **Step 3: Değişiklikleri doğrula ve commit at**

Commit: `feat(deskwidgets): add Sparkline and upgrade SystemWidget`

---

### Task 4: `MediaWidget.qml` ve `DesktopWidgets.qml` (Hava Durumu) Yükseltmesi

**Files:**
- Modify: `modules/deskwidgets/MediaWidget.qml`
- Modify: `modules/deskwidgets/DesktopWidgets.qml`

**Interfaces:**
- Consumes: `DeskCard`, `Mpris`, `NowPlayingState`, `WeatherState`, `WeatherPanelState`, `PopupManager`, `Qt5Compat.GraphicalEffects`
- Produces: Zenginleştirilmiş Medya ve Hava Durumu masaüstü kartları

- [ ] **Step 1: `MediaWidget.qml` bileşenini albüm kapağı, süre ve hover kontrollerle güncelle**

`DeskCard` `cardWidth: Math.round(280 * SettingsState.scaleFactor)`, `clickable: true`, `onClicked: { PopupManager.closeAllExcept("nowplaying"); NowPlayingState.toggle() }`. Üstte oynatıcı adı rozeti + canlı durum noktası; ortada 56×56 yuvarlatılmış albüm kapağı (`OpacityMask`, fallback `󰎈`) + başlık/sanatçı; altta sürüklenebilir seek bar + `mm:ss` geçen/toplam süre; en altta hover efektli dairesel geri / vurgu oynat-duraklat / ileri butonları.

- [ ] **Step 2: `DesktopWidgets.qml` (Hava Durumu) bileşenini tahmin ve tıklama ile güncelle**

`DeskCard` `clickable: true`, `onClicked: { PopupManager.closeAllExcept("weather"); WeatherPanelState.toggle() }`. Üst satırda konum ikonu + şehir adı + `WeatherState.hasForecast` iken `↑max° ↓min°` özeti; mevcut sıcaklık/durum + hissedilen/nem/rüzgar satırı; altında `WeatherState.hourlyForecast.length > 0` iken 4 sütunlu mini saatlik tahmin şeridi.

- [ ] **Step 3: Değişiklikleri doğrula ve commit at**

Commit: `feat(deskwidgets): upgrade MediaWidget and Weather card`

---

### Task 5: `CalendarWidget.qml` ve `ClockWidget.qml` Yükseltmesi + Canlı Doğrulama

**Files:**
- Modify: `modules/deskwidgets/CalendarWidget.qml`
- Modify: `modules/deskwidgets/ClockWidget.qml`

**Interfaces:**
- Consumes: `DeskCard`, `CalendarState`, `TimeFormat`, `PopupManager`, `SettingsState`
- Produces: Ay gezintili `CalendarWidget`, `DeskCard` tabanlı akıcı `ClockWidget`

- [ ] **Step 1: `CalendarWidget.qml` bileşenine ay gezintisi, "Bugün" dönüşü ve tıklama ekle**

Yerel `viewMonth` ve `viewYear` durumları ile `prevMonth()`, `nextMonth()`, `resetToday()` fonksiyonlarını ekle. `DeskCard` `clickable: true`, `onClicked: { PopupManager.closeAllExcept("calendar"); CalendarState.toggle() }`. Başlık satırında ay/yıl + farklı aydaysa "Bugün" kısayolu + hover tepkili `‹` / `›` butonları.

- [ ] **Step 2: `ClockWidget.qml` bileşenini `DeskCard` üzerine taşı ve analog kadranı cilala**

Mevcut tekrarlı `PanelWindow` + `Rectangle` yapısını `DeskCard` ile değiştir (`widgetId: "clock"`, `shown: SettingsState.showClockWidget`, `corner: SettingsState.clockWidgetCorner`). Analog modda 60 kadran çizgisi (12 saat + 48 ince dakika), akıcı saniye ibresi (`isAnalog && showSecs` iken 100ms timer ile `(s + ms/1000) * 6` derece) ve tema renkleri kullan.

- [ ] **Step 3: Quickshell'i canlı yeniden yükle, hata loglarını kontrol et ve görsel doğrula**

Run: Quickshell reload/log kontrolü (`journalctl` veya stderr kontrolü) — QML yükleme hatası, `ReferenceError` veya `TypeError` olmamalı.
Commit: `feat(deskwidgets): upgrade CalendarWidget and migrate ClockWidget to DeskCard`
