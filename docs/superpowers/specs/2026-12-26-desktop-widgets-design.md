# Masaüstü Widget Geliştirme Tasarımı

**Tarih:** 2026-12-26  
**Durum:** Onaylandı  
**Kapsam:** `modules/deskwidgets/`, `services/SystemInfo.qml`, `services/WeatherState.qml`, `services/SettingsState.qml`, `services/I18n.qml`, `modules/settings/Settings.qml`

## Amaç

Mevcut 5 masaüstü widget'ını (Hava Durumu, Saat, Sistem, Medya, Takvim) köşe tabanlı yerleşim düzenini bozmadan görsel bütünlük, etkileşim ve bilgi yoğunluğu açısından geliştirmek.

## Hedefler

- **Ortak kart sistemi ve görünüm seçenekleri:** 5 widget'ın tamamı (`ClockWidget` dahil) `DeskCard` bileşenini kullanır. Kartlar ince vurgu çizgisi ve hover tepkileri kazanır; Ayarlar > Masaüstü sekmesinden kart stili (`card` / `glass` / `minimal`) ve kart saydamlığı (`%20–100`) seçilebilir.
- **Medya widget'ı:** Yuvarlatılmış albüm kapağı (fallback ikonlu), oynatıcı adı, sürüklenebilir ilerleme çubuğu + geçen/toplam süre (`mm:ss`), hover tepkili dairesel kontroller ve karta tıklayınca `NowPlayingPanel` açma.
- **Sistem widget'ı:** CPU ve RAM için canlı mini geçmiş çizgi grafiği (`Sparkline`), başlıkta CPU sıcaklığı rozeti ve karta tıklayınca `SystemMonitorPanel` açma.
- **Hava Durumu widget'ı:** Günün en yüksek/en düşük sıcaklığı, önümüzdeki 4 üç saatlik dilim için mini tahmin şeridi ve karta tıklayınca `WeatherPanel` açma.
- **Takvim widget'ı:** Başlıkta önceki/sonraki ay okları, farklı aya geçildiğinde "Bugün" dönüş kısayolu ve karta tıklayınca tam `Calendar` panelini açma.
- **Saat widget'ı:** `DeskCard` üzerine taşınarak diğer kartlarla birebir aynı stil ve yığılma animasyonuna kavuşur; analog modda 60'lık kadran çizgileri ve akıcı saniye ibresi kazanır.

## Hedef Dışı

- Serbest sürükle-bırak (drag-and-drop) koordinat sistemi veya yeni widget türleri eklemek.
- Mevcut `DesktopLayout` köşe yığılma mekanizmasını değiştirmek.

## Yaklaşımlar

1. **Mevcut `DeskCard` + servis katmanını genişletme (Seçilen):** Tüm widget'ları ortak `DeskCard` üzerinde birleştirir, mevcut `SystemInfo` ve `WeatherState` servislerine ek ağ isteği veya yeni arka plan süreci eklemeden sıcaklık, geçmiş ve tahmin verisi ekler.
2. **Her widget için bağımsız pencere/servis yazma (Elendi):** `ClockWidget`'taki gibi kod tekrarına yol açar, stil/saydamlık ayarının tek merkezden yönetimini bozar ve ek süreç yükü oluşturur.

## Kısıtlar ve Kurallar

- Tema renkleri `Colors` singleton'ından alınır (sabit `#F5F5F5` yerine `Colors.foreground`); tüm boyutlar `SettingsState.scaleFactor` ile ölçeklenir.
- Yeni ayar anahtarları `SettingsState.persistedKeys` listesine eklenir; tüm yeni metinler `I18n.qml` içinde hem `tr` hem `en` olarak tanımlanır.
- Kart içi etkileşimli elemanlar (medya butonları, seek bar, takvim ay okları) kendi tıklamasını yakalar; kart tıklaması yalnızca boş alanlarda ilgili tam paneli açar (`PopupManager.closeAllExcept(...)` ile).
