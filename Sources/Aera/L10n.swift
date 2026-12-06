import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case en = "en"
    case cs = "cs"
    case sk = "sk"
    case de = "de"
    case es = "es"
    case it = "it"

    var id: String { rawValue }

    var shortCode: String { rawValue.uppercased() }

    var displayName: String {
        switch self {
        case .en: return "English"
        case .cs: return "Čeština"
        case .sk: return "Slovenčina"
        case .de: return "Deutsch"
        case .es: return "Español"
        case .it: return "Italiano"
        }
    }
}

struct L10n {
    let lang: AppLanguage

    var statusDisabled: String {
        switch lang {
        case .en: return "Paused"
        case .cs: return "Pozastaveno"
        case .sk: return "Pozastavené"
        case .de: return "Pausiert"
        case .es: return "En pausa"
        case .it: return "In pausa"
        }
    }

    var statusWaitingPermission: String {
        switch lang {
        case .en: return "Waiting for Accessibility"
        case .cs: return "Čeká na Zpřístupnění"
        case .sk: return "Čaká na Prístupnosť"
        case .de: return "Wartet auf Bedienungshilfen"
        case .es: return "Esperando Accesibilidad"
        case .it: return "In attesa di Accessibilità"
        }
    }

    var statusActive: String {
        switch lang {
        case .en: return "Active • 0 ms release delay"
        case .cs: return "Aktivní • 0 ms zpoždění puštění"
        case .sk: return "Aktívne • 0 ms oneskorenie pustenia"
        case .de: return "Aktiv • 0 ms Verzögerung"
        case .es: return "Activo • 0 ms al soltar"
        case .it: return "Attivo • 0 ms al rilascio"
        }
    }

    var statusArmed: String {
        switch lang {
        case .en: return "Ready for 2nd tap…"
        case .cs: return "Připraveno na 2. dotyk…"
        case .sk: return "Pripravené na 2. dotyk…"
        case .de: return "Bereit für 2. Tipp…"
        case .es: return "Listo para el 2.º toque…"
        case .it: return "Pronto per il 2° tocco…"
        }
    }

    var statusDragging: String {
        switch lang {
        case .en: return "Dragging active"
        case .cs: return "Tažení aktivní"
        case .sk: return "Ťahanie aktívne"
        case .de: return "Ziehen aktiv"
        case .es: return "Arrastrando"
        case .it: return "Trascinamento attivo"
        }
    }

    var accessibilityBanner: String {
        switch lang {
        case .en: return "Accessibility permission is required so Aera can turn trackpad movement into zero-delay dragging."
        case .cs: return "Chybí oprávnění Zpřístupnění (Accessibility). Bez něj nemůže Aera převádět pohyb na tažení."
        case .sk: return "Chýba oprávnenie Prístupnosť (Accessibility). Bez neho nemôže Aera prevádzať pohyb na ťahanie."
        case .de: return "Bedienungshilfen-Berechtigung erforderlich, damit Aera Trackpad-Bewegungen in Ziehen ohne Verzögerung umwandeln kann."
        case .es: return "Se requiere permiso de Accesibilidad para que Aera convierta el movimiento del trackpad en arrastre sin retraso."
        case .it: return "È richiesto il permesso di Accessibilità affinché Aera converta il movimento del trackpad in trascinamento istantaneo."
        }
    }

    var openAccessibilityBtn: String {
        switch lang {
        case .en: return "Open Settings → Accessibility"
        case .cs: return "Otevřít Nastavení → Zpřístupnění"
        case .sk: return "Otvoriť Nastavenia → Prístupnosť"
        case .de: return "Einstellungen → Bedienungshilfen"
        case .es: return "Abrir Ajustes → Accesibilidad"
        case .it: return "Apri Impostazioni → Accessibilità"
        }
    }

    var builtInDragWarning: String {
        switch lang {
        case .en: return "macOS built-in “Use trackpad for dragging” is ON — turn it off for 0 ms release delay."
        case .cs: return "Vestavěné „Přetahování trackpadem“ v macOS je zapnuté — vypni ho pro nulové zpoždění."
        case .sk: return "Vstavané „Ťahanie trackpadom“ v macOS je zapnuté — vypni ho pre nulové oneskorenie."
        case .de: return "macOS „Trackpad zum Bewegen verwenden“ ist AN — ausschalten für 0 ms Verzögerung."
        case .es: return "El arrastre integrado de macOS está activado — desactívalo para obtener 0 ms de retraso."
        case .it: return "Il trascinamento integrato di macOS è ATTIVO — disattivalo per 0 ms di ritardo."
        }
    }

    var openTrackpadOptionsBtn: String {
        switch lang {
        case .en: return "Open Trackpad Options"
        case .cs: return "Otevřít Volby trackpadu"
        case .sk: return "Otvoriť Možnosti trackpadu"
        case .de: return "Trackpad-Optionen öffnen"
        case .es: return "Abrir opciones del trackpad"
        case .it: return "Apri opzioni trackpad"
        }
    }

    func touchCountLabel(_ count: Int) -> String {
        switch lang {
        case .en: return "Touch: \(count) \(count == 1 ? "finger" : "fingers")"
        case .cs: return "Dotyk: \(count) prstů"
        case .sk: return "Dotyk: \(count) prstov"
        case .de: return "Touch: \(count) Finger"
        case .es: return "Toque: \(count) \(count == 1 ? "dedo" : "dedos")"
        case .it: return "Tocco: \(count) \(count == 1 ? "dito" : "dita")"
        }
    }

    var waitingForTouch: String {
        switch lang {
        case .en: return "Waiting for touch…"
        case .cs: return "Čeká na dotyk…"
        case .sk: return "Čaká na dotyk…"
        case .de: return "Wartet auf Touch…"
        case .es: return "Esperando toque…"
        case .it: return "In attesa di tocco…"
        }
    }

    var windowsModeTitle: String {
        switch lang {
        case .en: return "Windows Mode (no accidental click)"
        case .cs: return "Windows režim (bez nechtěného kliku)"
        case .sk: return "Windows režim (bez nechceného kliku)"
        case .de: return "Windows-Modus (kein Fehlklick)"
        case .es: return "Modo Windows (sin clic accidental)"
        case .it: return "Modalità Windows (nessun clic errato)"
        }
    }

    var windowsModeSub: String {
        switch lang {
        case .en: return "First tap won't click links or buttons before dragging"
        case .cs: return "První klepnutí neotevře odkaz ani tlačítko před tažením"
        case .sk: return "Prvé klepnutie neotvorí odkaz ani tlačidlo pred ťahaním"
        case .de: return "Erster Tipp öffnet keine Links oder Buttons vor dem Ziehen"
        case .es: return "El primer toque no abre enlaces ni botones al arrastrar"
        case .it: return "Il primo tocco non clicca link o pulsanti prima di trascinare"
        }
    }

    var cursorTitle: String {
        switch lang {
        case .en: return "Windows Precision Cursor"
        case .cs: return "Windows Precision kurzor"
        case .sk: return "Windows Precision kurzor"
        case .de: return "Windows Precision Cursor"
        case .es: return "Cursor Windows Precision"
        case .it: return "Cursore Windows Precision"
        }
    }

    var openCoreOnly: String {
        switch lang {
        case .en: return "OpenCore only"
        case .cs: return "Jen OpenCore"
        case .sk: return "Len OpenCore"
        case .de: return "Nur OpenCore"
        case .es: return "Solo OpenCore"
        case .it: return "Solo OpenCore"
        }
    }

    var modeCustomSpeed: String {
        switch lang {
        case .en: return "Custom Speed"
        case .cs: return "Vlastní rychlost"
        case .sk: return "Vlastná rýchlosť"
        case .de: return "Eigene Kurve"
        case .es: return "Velocidad"
        case .it: return "Velocità"
        }
    }

    var modeLinear: String {
        switch lang {
        case .en: return "Linear (0.0)"
        case .cs: return "Lineární (0.0)"
        case .sk: return "Lineárne (0.0)"
        case .de: return "Linear (0.0)"
        case .es: return "Lineal (0.0)"
        case .it: return "Lineare (0.0)"
        }
    }

    var trackpadSpeedSlider: String {
        switch lang {
        case .en: return "Trackpad speed & curve"
        case .cs: return "Rychlost & křivka trackpadu"
        case .sk: return "Rýchlosť & krivka trackpadu"
        case .de: return "Trackpad-Tempo & Kurve"
        case .es: return "Velocidad y curva del trackpad"
        case .it: return "Velocità e curva trackpad"
        }
    }

    var nativeIOKitNote: String {
        switch lang {
        case .en: return "Native IOKit • External mouse untouched"
        case .cs: return "Nativní IOKit • Externí myš beze změny"
        case .sk: return "Natívny IOKit • Externá myš bez zmeny"
        case .de: return "Natives IOKit • Externe Maus unverändert"
        case .es: return "IOKit nativo • Ratón externo intacto"
        case .it: return "IOKit nativo • Mouse esterno invariato"
        }
    }

    var advancedTitle: String {
        switch lang {
        case .en: return "Sensitivity Tuning"
        case .cs: return "Doladění citlivosti"
        case .sk: return "Doladenie citlivosti"
        case .de: return "Empfindlichkeit anpassen"
        case .es: return "Ajuste de sensibilidad"
        case .it: return "Regolazione sensibilità"
        }
    }

    var doubleTapWindow: String {
        switch lang {
        case .en: return "Double-tap window"
        case .cs: return "Okno pro double-tap"
        case .sk: return "Okno pre double-tap"
        case .de: return "Doppeltipp-Fenster"
        case .es: return "Ventana de doble toque"
        case .it: return "Finestra doppio tocco"
        }
    }

    var dragThreshold: String {
        switch lang {
        case .en: return "Drag start distance"
        case .cs: return "Práh pohybu pro start tažení"
        case .sk: return "Prah pohybu pre štart ťahania"
        case .de: return "Bewegungsschwelle"
        case .es: return "Umbral de movimiento"
        case .it: return "Soglia di movimento"
        }
    }

    var holdToDrag: String {
        switch lang {
        case .en: return "Hold-to-drag delay"
        case .cs: return "Podržení pro start bez pohybu"
        case .sk: return "Podržanie pre štart bez pohybu"
        case .de: return "Halten zum Ziehen"
        case .es: return "Mantener para arrastrar"
        case .it: return "Tieni premuto per trascinare"
        }
    }

    func statsLine(trackpads: Int, drags: Int) -> String {
        switch lang {
        case .en: return "Trackpads: \(trackpads) • Drags: \(drags)"
        case .cs: return "Trackpady: \(trackpads) • Tažení: \(drags)"
        case .sk: return "Trackpady: \(trackpads) • Ťahania: \(drags)"
        case .de: return "Trackpads: \(trackpads) • Züge: \(drags)"
        case .es: return "Trackpads: \(trackpads) • Arrastres: \(drags)"
        case .it: return "Trackpad: \(trackpads) • Trascinamenti: \(drags)"
        }
    }

    var launchAtLogin: String {
        switch lang {
        case .en: return "Launch at login"
        case .cs: return "Po přihlášení"
        case .sk: return "Po prihlásení"
        case .de: return "Autostart"
        case .es: return "Al iniciar"
        case .it: return "All'avvio"
        }
    }

    var reloadTrackpadHelp: String {
        switch lang {
        case .en: return "Reload trackpad"
        case .cs: return "Znovu načíst trackpad"
        case .sk: return "Znova načítať trackpad"
        case .de: return "Trackpad neu laden"
        case .es: return "Recargar trackpad"
        case .it: return "Ricarica trackpad"
        }
    }

    var quitBtn: String {
        switch lang {
        case .en: return "Quit"
        case .cs: return "Ukončit"
        case .sk: return "Ukončiť"
        case .de: return "Beenden"
        case .es: return "Salir"
        case .it: return "Esci"
        }
    }

    var checkForUpdates: String {
        switch lang {
        case .en: return "Check for Updates"
        case .cs: return "Zkontrolovat aktualizace"
        case .sk: return "Skontrolovať aktualizácie"
        case .de: return "Nach Updates suchen"
        case .es: return "Buscar actualizaciones"
        case .it: return "Controlla aggiornamenti"
        }
    }

    var checkingUpdates: String {
        switch lang {
        case .en: return "Checking..."
        case .cs: return "Kontroluji..."
        case .sk: return "Kontrolujem..."
        case .de: return "Suche..."
        case .es: return "Buscando..."
        case .it: return "Controllo..."
        }
    }

    func upToDateText(_ version: String) -> String {
        switch lang {
        case .en: return "Up to date (v\(version))"
        case .cs: return "Aktuální verze (v\(version))"
        case .sk: return "Aktuálna verzia (v\(version))"
        case .de: return "Aktuell (v\(version))"
        case .es: return "Actualizado (v\(version))"
        case .it: return "Aggiornato (v\(version))"
        }
    }

    func updateAvailableText(_ version: String) -> String {
        switch lang {
        case .en: return "Update available: v\(version)"
        case .cs: return "Nová verze: v\(version)"
        case .sk: return "Nová verzia: v\(version)"
        case .de: return "Update verfügbar: v\(version)"
        case .es: return "Nueva versión: v\(version)"
        case .it: return "Aggiornamento: v\(version)"
        }
    }

    var downloadUpdateBtn: String {
        switch lang {
        case .en: return "Download"
        case .cs: return "Stáhnout"
        case .sk: return "Stiahnuť"
        case .de: return "Laden"
        case .es: return "Descargar"
        case .it: return "Scarica"
        }
    }

    var updateCheckFailed: String {
        switch lang {
        case .en: return "Update check failed"
        case .cs: return "Kontrola se nezdařila"
        case .sk: return "Kontrola zlyhala"
        case .de: return "Prüfung fehlgeschlagen"
        case .es: return "Error al comprobar"
        case .it: return "Controllo non riuscito"
        }
    }
}
