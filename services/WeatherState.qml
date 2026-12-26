// services/WeatherState.qml
pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
    id: root

    property bool loaded: false
    property real tempC: 0
    property real feelsLikeC: 0
    property string condition: ""
    property string icon: "󰖐"
    property int humidity: 0
    property real windKmh: 0
    property string cityName: ""
    property real minTempC: 0
    property real maxTempC: 0
    property bool hasForecast: false
    property var hourlyForecast: []
    property bool _pendingRefresh: false

    function mapIcon(code) {
        const c = parseInt(code)
        if (c === 113) return "󰖙"           // Açık
        if (c === 116) return "󰖕"           // Parçalı bulutlu
        if ([119, 122].includes(c)) return "󰖐"   // Bulutlu/kapalı
        if ([143, 248, 260].includes(c)) return "󰖑"   // Sisli
        if ([176, 263, 266, 293, 296, 353].includes(c)) return "󰖗"   // Hafif yağmur
        if ([299, 302, 305, 308, 356, 359, 314, 311, 317, 320].includes(c)) return "󰖖"   // Yağmur
        if ([200, 386, 389, 392, 395].includes(c)) return "󰖓"   // Fırtına
        if ([323, 326, 329, 332, 335, 338, 350, 362, 365, 368, 371, 374, 377].includes(c)) return "󰖘"   // Kar
        return "󰖐"
    }

    function buildUrl() {
        const loc = (SettingsState.weatherLocation || "").trim()
        if (!loc) return "https://wttr.in/?format=j1"
        return "https://wttr.in/" + encodeURIComponent(loc) + "?format=j1"
    }

    property Process fetchProc: Process {
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text)
                    const current = data.current_condition[0]
                    root.tempC = parseFloat(current.temp_C)
                    root.feelsLikeC = parseFloat(current.FeelsLikeC)
                    root.condition = current.weatherDesc[0].value
                    root.humidity = parseInt(current.humidity)
                    root.windKmh = parseFloat(current.windspeedKmph)
                    root.icon = root.mapIcon(current.weatherCode)
                    root.cityName = data.nearest_area?.[0]?.areaName?.[0]?.value || ""

                    if (Array.isArray(data.weather) && data.weather.length > 0) {
                        const today = data.weather[0]
                        const minT = parseFloat(today?.mintempC)
                        const maxT = parseFloat(today?.maxtempC)
                        if (!isNaN(minT) && !isNaN(maxT)) {
                            root.minTempC = minT
                            root.maxTempC = maxT
                            root.hasForecast = true
                        } else {
                            root.hasForecast = false
                        }

                        const currentHour = new Date().getHours()
                        const slots = []
                        if (Array.isArray(today?.hourly)) {
                            for (let i = 0; i < today.hourly.length && slots.length < 4; i++) {
                                const h = today.hourly[i]
                                const hh = Math.floor((parseInt(h?.time || "0", 10) || 0) / 100)
                                const t = parseFloat(h?.tempC)
                                if (hh >= currentHour && !isNaN(t)) {
                                    slots.push({
                                        timeLabel: String(hh).padStart(2, "0") + ":00",
                                        tempC: t,
                                        icon: root.mapIcon(h?.weatherCode)
                                    })
                                }
                            }
                        }
                        if (slots.length < 4 && data.weather.length > 1 && Array.isArray(data.weather[1]?.hourly)) {
                            const tomorrowHourly = data.weather[1].hourly
                            for (let i = 0; i < tomorrowHourly.length && slots.length < 4; i++) {
                                const h = tomorrowHourly[i]
                                const hh = Math.floor((parseInt(h?.time || "0", 10) || 0) / 100)
                                const t = parseFloat(h?.tempC)
                                if (!isNaN(t)) {
                                    slots.push({
                                        timeLabel: String(hh).padStart(2, "0") + ":00",
                                        tempC: t,
                                        icon: root.mapIcon(h?.weatherCode)
                                    })
                                }
                            }
                        }
                        root.hourlyForecast = slots
                    } else {
                        root.hasForecast = false
                        root.hourlyForecast = []
                    }

                    root.loaded = true
                } catch (e) {
                    // Ağ hatası ya da parse sorunu — sessizce eski veriyi koru
                }
            }
        }
        onExited: {
            if (root._pendingRefresh) {
                root._pendingRefresh = false
                root.refresh()
            }
        }
    }

    function refresh() {
        if (fetchProc.running) {
            root._pendingRefresh = true
            return
        }
        fetchProc.command = ["curl", "-s", "-m", "10", root.buildUrl()]
        fetchProc.running = true
    }

    property Connections settingsConn: Connections {
        target: SettingsState
        function onWeatherLocationChanged() {
            if (SettingsState.loaded) root.refresh()
        }
        function onLoadedChanged() {
            if (SettingsState.loaded) root.refresh()
        }
    }

    property Timer refreshTimer: Timer {
        interval: SettingsState.weatherRefreshMinutes * 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
