import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case en, cs, sk, de, fr, es, it, pl, pt, nl, sv, tr, uk, ja, ko, zh

    var id: String { rawValue }
    var shortCode: String { rawValue.uppercased() }

    var displayName: String {
        switch self {
        case .en: return "English"
        case .cs: return "Čeština"
        case .sk: return "Slovenčina"
        case .de: return "Deutsch"
        case .fr: return "Français"
        case .es: return "Español"
        case .it: return "Italiano"
        case .pl: return "Polski"
        case .pt: return "Português"
        case .nl: return "Nederlands"
        case .sv: return "Svenska"
        case .tr: return "Türkçe"
        case .uk: return "Українська"
        case .ja: return "日本語"
        case .ko: return "한국어"
        case .zh: return "中文"
        }
    }

    static var defaultForSystem: AppLanguage {
        for pref in Locale.preferredLanguages {
            let code = String(pref.prefix(2)).lowercased()
            if let match = AppLanguage(rawValue: code) { return match }
        }
        let region: String
        if #available(macOS 13.0, *) {
            region = Locale.current.region?.identifier.uppercased() ?? ""
        } else {
            region = (Locale.current as NSLocale).object(forKey: .countryCode) as? String ?? ""
        }
        switch region {
        case "CZ": return .cs
        case "SK": return .sk
        case "DE", "AT", "CH", "LI": return .de
        case "FR", "MC": return .fr
        case "ES", "MX", "AR", "CO", "CL", "PE": return .es
        case "IT", "SM", "VA": return .it
        case "PL": return .pl
        case "PT", "BR": return .pt
        case "NL", "BE": return .nl
        case "SE": return .sv
        case "TR": return .tr
        case "UA": return .uk
        case "JP": return .ja
        case "KR": return .ko
        case "CN", "TW", "HK", "MO": return .zh
        default: return .en
        }
    }
}

struct L10n {
    let lang: AppLanguage

    private func t(_ map: [AppLanguage: String], en: String) -> String {
        map[lang] ?? en
    }

    var statusDisabled: String { t([.cs:"Pozastaveno",.sk:"Pozastavené",.de:"Pausiert",.fr:"En pause",.es:"En pausa",.it:"In pausa",.pl:"Wstrzymano",.pt:"Pausado",.nl:"Gepauzeerd",.sv:"Pausad",.tr:"Duraklatıldı",.uk:"Призупинено",.ja:"一時停止",.ko:"일시정지",.zh:"已暂停"], en: "Paused") }
    var statusWaitingPermission: String { t([.cs:"Čeká na Zpřístupnění",.sk:"Čaká na Prístupnosť",.de:"Wartet auf Bedienungshilfen",.fr:"En attente d'Accessibilité",.es:"Esperando Accesibilidad",.it:"In attesa di Accessibilità",.pl:"Czeka na Dostępność",.pt:"Aguardando Acessibilidade",.nl:"Wacht op Toegankelijkheid",.sv:"Väntar på Hjälpmedel",.tr:"Erişilebilirlik bekleniyor",.uk:"Очікує Доступність",.ja:"アクセシビリティ待機中",.ko:"손쉬운 사용 권한 대기 중",.zh:"等待辅助功能权限"], en: "Waiting for Accessibility") }
    var statusActive: String { t([.cs:"Aktivní • 0 ms zpoždění puštění",.sk:"Aktívne • 0 ms oneskorenie pustenia",.de:"Aktiv • 0 ms Verzögerung",.fr:"Actif • 0 ms au relâchement",.es:"Activo • 0 ms al soltar",.it:"Attivo • 0 ms al rilascio",.pl:"Aktywne • 0 ms opóźnienia",.pt:"Ativo • 0 ms ao soltar",.nl:"Actief • 0 ms vertraging",.sv:"Aktiv • 0 ms fördröjning",.tr:"Aktif • 0 ms gecikme",.uk:"Активно • 0 мс затримки",.ja:"有効 • 0 ms リリース",.ko:"활성 • 0ms 해제 지연",.zh:"已启用 • 0 ms 释放"], en: "Active • 0 ms release delay") }
    var statusArmed: String { t([.cs:"Připraveno na 2. dotyk…",.sk:"Pripravené na 2. dotyk…",.de:"Bereit für 2. Tipp…",.fr:"Prêt pour le 2e appui…",.es:"Listo para el 2.º toque…",.it:"Pronto per il 2° tocco…",.pl:"Gotowe na 2. stuknięcie…",.pt:"Pronto para o 2º toque…",.nl:"Klaar voor 2e tik…",.sv:"Redo för 2:a tryck…",.tr:"2. dokunuşa hazır…",.uk:"Готово до 2-го дотику…",.ja:"2回目のタップ待機中…",.ko:"두 번째 탭 대기 중…",.zh:"等待第二次轻点…"], en: "Ready for 2nd tap…") }
    var statusDragging: String { t([.cs:"Tažení aktivní",.sk:"Ťahanie aktívne",.de:"Ziehen aktiv",.fr:"Glissement actif",.es:"Arrastrando",.it:"Trascinamento attivo",.pl:"Przeciąganie aktywne",.pt:"Arrastando",.nl:"Slepen actief",.sv:"Dragning aktiv",.tr:"Sürükleme aktif",.uk:"Перетягування активне",.ja:"ドラッグ中",.ko:"드래그 중",.zh:"拖拽中"], en: "Dragging active") }
    var accessibilityBanner: String { t([.cs:"Chybí oprávnění Zpřístupnění (Accessibility). Bez něj nemůže Aera převádět pohyb na tažení.",.sk:"Chýba oprávnenie Prístupnosť (Accessibility). Bez neho nemôže Aera prevádzať pohyb na ťahanie.",.de:"Bedienungshilfen-Berechtigung erforderlich für Ziehen ohne Verzögerung.",.fr:"L'autorisation d'Accessibilité est requise pour le glissement sans délai.",.es:"Se requiere permiso de Accesibilidad para arrastrar sin retraso.",.it:"È richiesto il permesso di Accessibilità per il trascinamento istantaneo.",.pl:"Wymagane uprawnienie Dostępność do przeciągania bez opóźnienia.",.pt:"Permissão de Acessibilidade necessária para arrastar sem atraso.",.nl:"Toegankelijkheid is vereist voor slepen zonder vertraging.",.sv:"Hjälpmedelsbehörighet krävs för dragning utan fördröjning.",.tr:"Gecikmesiz sürükleme için Erişilebilirlik izni gerekli.",.uk:"Потрібен дозвіл Доступність для перетягування без затримки.",.ja:"遅延なしドラッグにはアクセシビリティ権限が必要です。",.ko:"지연 없는 드래그를 위해 손쉬운 사용 권한이 필요합니다.",.zh:"需要辅助功能权限以启用零延迟拖拽。"], en: "Accessibility permission is required so Aera can turn trackpad movement into zero-delay dragging.") }
    var openAccessibilityBtn: String { t([.cs:"Otevřít Nastavení → Zpřístupnění",.sk:"Otvoriť Nastavenia → Prístupnosť",.de:"Einstellungen → Bedienungshilfen",.fr:"Réglages → Accessibilité",.es:"Abrir Ajustes → Accesibilidad",.it:"Apri Impostazioni → Accessibilità",.pl:"Ustawienia → Dostępność",.pt:"Ajustes → Acessibilidade",.nl:"Instellingen → Toegankelijkheid",.sv:"Inställningar → Hjälpmedel",.tr:"Ayarlar → Erişilebilirlik",.uk:"Налаштування → Доступність",.ja:"設定 → アクセシビリティを開く",.ko:"설정 → 손쉬운 사용 열기",.zh:"打开设置 → 辅助功能"], en: "Open Settings → Accessibility") }
    var builtInDragWarning: String { t([.cs:"Vestavěné „Přetahování trackpadem“ v macOS je zapnuté — vypni ho pro nulové zpoždění.",.sk:"Vstavané „Ťahanie trackpadom“ v macOS je zapnuté — vypni ho pre nulové oneskorenie.",.de:"macOS „Trackpad zum Bewegen verwenden“ ist AN — ausschalten für 0 ms.",.fr:"Le glissement natif de macOS est activé — désactivez-le pour 0 ms.",.es:"El arrastre integrado de macOS está activado — desactívalo para 0 ms.",.it:"Il trascinamento integrato di macOS è ATTIVO — disattivalo per 0 ms.",.pl:"Wbudowane przeciąganie macOS jest włączone — wyłącz je dla 0 ms.",.pt:"Arrastar nativo do macOS está ativo — desative para 0 ms.",.nl:"macOS slepen staat AAN — zet uit voor 0 ms vertraging.",.sv:"Inbyggd macOS-dragning är PÅ — stäng av för 0 ms.",.tr:"macOS yerleşik sürükleme AÇIK — 0 ms için kapatın.",.uk:"Вбудоване перетягування macOS увімкнено — вимкніть для 0 мс.",.ja:"macOS 標準のドラッグがオンです — 0 ms にするにはオフにしてください。",.ko:"macOS 기본 드래그가 켜져 있습니다 — 0ms를 위해 꺼주세요.",.zh:"macOS 内置触控板拖拽已开启 — 请关闭以获得 0 ms 释放。"], en: "macOS built-in “Use trackpad for dragging” is ON — turn it off for 0 ms release delay.") }
    var openTrackpadOptionsBtn: String { t([.cs:"Otevřít Volby trackpadu",.sk:"Otvoriť Možnosti trackpadu",.de:"Trackpad-Optionen öffnen",.fr:"Options du trackpad",.es:"Abrir opciones del trackpad",.it:"Apri opzioni trackpad",.pl:"Opcje gładzika",.pt:"Opções do trackpad",.nl:"Trackpad-opties openen",.sv:"Öppna styrplatteval",.tr:"İzleme Dörtgeni Seçenekleri",.uk:"Параметри трекпада",.ja:"トラックパッドオプションを開く",.ko:"트랙패드 옵션 열기",.zh:"打开触控板选项"], en: "Open Trackpad Options") }

    func touchCountLabel(_ count: Int) -> String {
        switch lang {
        case .cs: return "Dotyk: \(count) prstů"
        case .sk: return "Dotyk: \(count) prstov"
        case .de: return "Touch: \(count) Finger"
        case .fr: return "Toucher : \(count)"
        case .es: return "Toque: \(count)"
        case .it: return "Tocco: \(count)"
        case .pl: return "Dotyk: \(count)"
        case .pt: return "Toque: \(count)"
        case .nl: return "Aanraking: \(count)"
        case .sv: return "Tryck: \(count)"
        case .tr: return "Dokunma: \(count)"
        case .uk: return "Дотик: \(count)"
        case .ja: return "タッチ: \(count)本"
        case .ko: return "터치: \(count)손가락"
        case .zh: return "触控: \(count)指"
        default: return "Touch: \(count) \(count == 1 ? "finger" : "fingers")"
        }
    }

    var waitingForTouch: String { t([.cs:"Čeká na dotyk…",.sk:"Čaká na dotyk…",.de:"Wartet auf Touch…",.fr:"En attente…",.es:"Esperando toque…",.it:"In attesa di tocco…",.pl:"Oczekuje na dotyk…",.pt:"Aguardando toque…",.nl:"Wacht op aanraking…",.sv:"Väntar på tryck…",.tr:"Dokunma bekleniyor…",.uk:"Очікує дотик…",.ja:"タッチ待機中…",.ko:"터치 대기 중…",.zh:"等待触控…"], en: "Waiting for touch…") }
    var windowsModeTitle: String { t([.cs:"Windows režim (bez nechtěného kliku)",.sk:"Windows režim (bez nechceného kliku)",.de:"Windows-Modus (kein Fehlklick)",.fr:"Mode Windows (sans clic accidentel)",.es:"Modo Windows (sin clic accidental)",.it:"Modalità Windows (nessun clic errato)",.pl:"Tryb Windows (bez przypadkowych kliknięć)",.pt:"Modo Windows (sem clique acidental)",.nl:"Windows-modus (geen misklik)",.sv:"Windows-läge (inga felklick)",.tr:"Windows Modu (yanlış tıklama yok)",.uk:"Режим Windows (без хибних кліків)",.ja:"Windows モード (誤クリック防止)",.ko:"Windows 모드 (오클릭 방지)",.zh:"Windows 模式 (防误触点击)"], en: "Windows Mode (no accidental click)") }
    var windowsModeSub: String { t([.cs:"První klepnutí neotevře odkaz ani tlačítko před tažením",.sk:"Prvé klepnutie neotvorí odkaz ani tlačidlo pred ťahaním",.de:"Erster Tipp öffnet keine Links oder Buttons vor dem Ziehen",.fr:"Le premier appui ne clique pas sur les liens avant le glissement",.es:"El primer toque no abre enlaces ni botones al arrastrar",.it:"Il primo tocco non clicca link o pulsanti prima di trascinare",.pl:"Pierwsze stuknięcie nie klika linków przed przeciąganiem",.pt:"O primeiro toque não clica em links antes de arrastar",.nl:"Eerste tik klikt geen links vóór het slepen",.sv:"Första trycket klickar inte länkar före dragning",.tr:"İlk dokunuş sürüklemeden önce bağlantılara tıklamaz",.uk:"Перший дотик не натискає посилання перед перетягуванням",.ja:"ドラッグ前の最初のタップでリンクを誤クリックしません",.ko:"드래그 전 첫 탭이 링크나 버튼을 누르지 않습니다",.zh:"拖拽前的首次轻点不会误触发链接或按钮"], en: "First tap won't click links or buttons before dragging") }
    var cursorTitle: String { t([.cs:"Windows Precision kurzor",.sk:"Windows Precision kurzor",.de:"Windows Precision Cursor",.fr:"Curseur Windows Precision",.es:"Cursor Windows Precision",.it:"Cursore Windows Precision",.pl:"Kursor Windows Precision",.pt:"Cursor Windows Precision",.nl:"Windows Precision-cursor",.sv:"Windows Precision-pekare",.tr:"Windows Precision İmleci",.uk:"Курсор Windows Precision",.ja:"Windows Precision カーソル",.ko:"Windows Precision 커서",.zh:"Windows 精确指针"], en: "Windows Precision Cursor") }
    var openCoreOnly: String { t([.cs:"Jen OpenCore",.sk:"Len OpenCore",.de:"Nur OpenCore",.fr:"OpenCore uniquement",.es:"Solo OpenCore",.it:"Solo OpenCore",.pl:"Tylko OpenCore",.pt:"Apenas OpenCore",.nl:"Alleen OpenCore",.sv:"Endast OpenCore",.tr:"Sadece OpenCore",.uk:"Лише OpenCore",.ja:"OpenCore 専用",.ko:"OpenCore 전용",.zh:"仅限 OpenCore"], en: "OpenCore only") }
    var modeCustomSpeed: String { t([.cs:"Vlastní rychlost",.sk:"Vlastná rýchlosť",.de:"Eigene Kurve",.fr:"Vitesse perso",.es:"Velocidad",.it:"Velocità",.pl:"Własna szybkość",.pt:"Velocidade",.nl:"Eigen snelheid",.sv:"Egen fart",.tr:"Özel Hız",.uk:"Власна швидкість",.ja:"カスタム速度",.ko:"사용자 속도",.zh:"自定义速度"], en: "Custom Speed") }
    var modeLinear: String { t([.cs:"Lineární (0.0)",.sk:"Lineárne (0.0)",.de:"Linear (0.0)",.fr:"Linéaire (0.0)",.es:"Lineal (0.0)",.it:"Lineare (0.0)",.pl:"Liniowa (0.0)",.pt:"Linear (0.0)",.nl:"Lineair (0.0)",.sv:"Linjär (0.0)",.tr:"Doğrusal (0.0)",.uk:"Лінійна (0.0)",.ja:"リニア (0.0)",.ko:"선형 (0.0)",.zh:"线性 (0.0)"], en: "Linear (0.0)") }
    var trackpadSpeedSlider: String { t([.cs:"Rychlost & křivka trackpadu",.sk:"Rýchlosť & krivka trackpadu",.de:"Trackpad-Tempo & Kurve",.fr:"Vitesse et courbe",.es:"Velocidad y curva",.it:"Velocità e curva",.pl:"Szybkość i krzywa",.pt:"Velocidade e curva",.nl:"Snelheid & curve",.sv:"Hastighet & kurva",.tr:"Hız ve eğri",.uk:"Швидкість і крива",.ja:"速度とカーブ",.ko:"트랙패드 속도 및 곡선",.zh:"触控板速度与曲线"], en: "Trackpad speed & curve") }
    var nativeIOKitNote: String { t([.cs:"Nativní IOKit • Externí myš beze změny",.sk:"Natívny IOKit • Externá myš bez zmeny",.de:"Natives IOKit • Externe Maus unverändert",.fr:"IOKit natif • Souris externe intacte",.es:"IOKit nativo • Ratón externo intacto",.it:"IOKit nativo • Mouse esterno invariato",.pl:"Natywny IOKit • Mysz bez zmian",.pt:"IOKit nativo • Mouse externo intacto",.nl:"Native IOKit • Externe muis ongewijzigd",.sv:"Nativ IOKit • Extern mus orörd",.tr:"Yerel IOKit • Harici fare etkilenmez",.uk:"Нативний IOKit • Зовнішня миша без змін",.ja:"ネイティブ IOKit • 外付けマウスは影響なし",.ko:"네이티브 IOKit • 외장 마우스 영향 없음",.zh:"原生 IOKit • 不影响外接鼠标"], en: "Native IOKit • External mouse untouched") }
    var advancedTitle: String { t([.cs:"Doladění citlivosti",.sk:"Doladenie citlivosti",.de:"Empfindlichkeit anpassen",.fr:"Réglage de sensibilité",.es:"Ajuste de sensibilidad",.it:"Regolazione sensibilità",.pl:"Regulacja czułości",.pt:"Ajuste de sensibilidade",.nl:"Gevoeligheid aanpassen",.sv:"Känslighetsinställning",.tr:"Hassasiyet Ayarı",.uk:"Налаштування чутливості",.ja:"感度調整",.ko:"감도 세부 조정",.zh:"灵敏度微调"], en: "Sensitivity Tuning") }
    var doubleTapWindow: String { t([.cs:"Okno pro double-tap",.sk:"Okno pre double-tap",.de:"Doppeltipp-Fenster",.fr:"Fenêtre double appui",.es:"Ventana de doble toque",.it:"Finestra doppio tocco",.pl:"Okno podwójnego stuknięcia",.pt:"Janela de toque duplo",.nl:"Dubbeltik-venster",.sv:"Dubbeltrycksfönster",.tr:"Çift dokunma penceresi",.uk:"Вікно подвійного дотику",.ja:"ダブルタップ間隔",.ko:"더블 탭 시간 창",.zh:"双击时间窗口"], en: "Double-tap window") }
    var dragThreshold: String { t([.cs:"Práh pohybu pro start tažení",.sk:"Prah pohybu pre štart ťahania",.de:"Bewegungsschwelle",.fr:"Seuil de glissement",.es:"Umbral de movimiento",.it:"Soglia di movimento",.pl:"Próg ruchu",.pt:"Distância para arrastar",.nl:"Sleepdrempel",.sv:"Startavstånd",.tr:"Sürükleme eşiği",.uk:"Поріг руху",.ja:"ドラッグ開始距離",.ko:"드래그 시작 거리",.zh:"拖拽触发距离"], en: "Drag start distance") }
    var holdToDrag: String { t([.cs:"Podržení pro start bez pohybu",.sk:"Podržanie pre štart bez pohybu",.de:"Halten zum Ziehen",.fr:"Maintien pour glisser",.es:"Mantener para arrastrar",.it:"Tieni premuto per trascinare",.pl:"Przytrzymanie do przeciągania",.pt:"Segurar para arrastar",.nl:"Vasthouden om te slepen",.sv:"Håll för att dra",.tr:"Sürüklemek için basılı tutma",.uk:"Утримання для старту",.ja:"長押しドラッグ遅延",.ko:"길게 눌러 드래그 지연",.zh:"长按触发延迟"], en: "Hold-to-drag delay") }

    func statsLine(trackpads: Int, drags: Int) -> String {
        switch lang {
        case .cs: return "Trackpady: \(trackpads) • Tažení: \(drags)"
        case .sk: return "Trackpady: \(trackpads) • Ťahania: \(drags)"
        case .de: return "Trackpads: \(trackpads) • Züge: \(drags)"
        case .fr: return "Trackpads : \(trackpads) • Glissements : \(drags)"
        case .es: return "Trackpads: \(trackpads) • Arrastres: \(drags)"
        case .it: return "Trackpad: \(trackpads) • Trascinamenti: \(drags)"
        case .pl: return "Gładziki: \(trackpads) • Przeciągnięcia: \(drags)"
        case .pt: return "Trackpads: \(trackpads) • Arrastos: \(drags)"
        case .nl: return "Trackpads: \(trackpads) • Slepen: \(drags)"
        case .sv: return "Styrplattor: \(trackpads) • Dragningar: \(drags)"
        case .tr: return "İzleme Dörtgeni: \(trackpads) • Sürükleme: \(drags)"
        case .uk: return "Трекпади: \(trackpads) • Перетягування: \(drags)"
        case .ja: return "トラックパッド: \(trackpads) • ドラッグ: \(drags)"
        case .ko: return "트랙패드: \(trackpads) • 드래그: \(drags)"
        case .zh: return "触控板: \(trackpads) • 拖拽: \(drags)"
        default: return "Trackpads: \(trackpads) • Drags: \(drags)"
        }
    }

    var launchAtLogin: String { t([.cs:"Po přihlášení",.sk:"Po prihlásení",.de:"Autostart",.fr:"Au démarrage",.es:"Al iniciar",.it:"All'avvio",.pl:"Przy logowaniu",.pt:"Ao iniciar",.nl:"Bij inloggen",.sv:"Vid inloggning",.tr:"Girişte başlat",.uk:"При вході",.ja:"ログイン時に開く",.ko:"로그인 시 열기",.zh:"登录时启动"], en: "Launch at login") }
    var reloadTrackpadHelp: String { t([.cs:"Znovu načíst trackpad",.sk:"Znova načítať trackpad",.de:"Trackpad neu laden",.fr:"Recharger le trackpad",.es:"Recargar trackpad",.it:"Ricarica trackpad",.pl:"Odśwież gładzik",.pt:"Recarregar trackpad",.nl:"Trackpad herladen",.sv:"Ladda om styrplatta",.tr:"İzleme dörtgenini yenile",.uk:"Перезавантажити трекпад",.ja:"トラックパッドを再読み込み",.ko:"트랙패드 새로고침",.zh:"重新加载触控板"], en: "Reload trackpad") }
    var quitBtn: String { t([.cs:"Ukončit",.sk:"Ukončiť",.de:"Beenden",.fr:"Quitter",.es:"Salir",.it:"Esci",.pl:"Zakończ",.pt:"Sair",.nl:"Stop",.sv:"Avsluta",.tr:"Çıkış",.uk:"Вийти",.ja:"終了",.ko:"종료",.zh:"退出"], en: "Quit") }
    var checkForUpdates: String { t([.cs:"Zkontrolovat aktualizace",.sk:"Skontrolovať aktualizácie",.de:"Nach Updates suchen",.fr:"Vérifier les mises à jour",.es:"Buscar actualizaciones",.it:"Controlla aggiornamenti",.pl:"Sprawdź aktualizacje",.pt:"Verificar atualizações",.nl:"Zoek updates",.sv:"Sök uppdateringar",.tr:"Güncellemeleri kontrol et",.uk:"Перевірити оновлення",.ja:"アップデートを確認",.ko:"업데이트 확인",.zh:"检查更新"], en: "Check for Updates") }
    var checkingUpdates: String { t([.cs:"Kontroluji...",.sk:"Kontrolujem...",.de:"Suche...",.fr:"Vérification...",.es:"Buscando...",.it:"Controllo...",.pl:"Sprawdzanie...",.pt:"Verificando...",.nl:"Controleren...",.sv:"Söker...",.tr:"Kontrol ediliyor...",.uk:"Перевірка...",.ja:"確認中...",.ko:"확인 중...",.zh:"检查中..."], en: "Checking...") }
    func upToDateText(_ version: String) -> String { "\(t([.cs:"Aktuální verze",.sk:"Aktuálna verzia",.de:"Aktuell",.fr:"À jour",.es:"Actualizado",.it:"Aggiornato",.pl:"Aktualna wersja",.pt:"Atualizado",.nl:"Up-to-date",.sv:"Uppdaterad",.tr:"Güncel",.uk:"Актуальна версія",.ja:"最新バージョン",.ko:"최신 버전",.zh:"已是最新"], en: "Up to date")) (v\(version))" }
    func updateAvailableText(_ version: String) -> String { "\(t([.cs:"Nová verze",.sk:"Nová verzia",.de:"Update verfügbar",.fr:"Mise à jour",.es:"Nueva versión",.it:"Aggiornamento",.pl:"Dostępna aktualizacja",.pt:"Nova versão",.nl:"Update beschikbaar",.sv:"Uppdatering",.tr:"Yeni sürüm",.uk:"Нова версія",.ja:"アップデートあり",.ko:"업데이트 있음",.zh:"有新版本"], en: "Update available")): v\(version)" }
    var downloadUpdateBtn: String { t([.cs:"Stáhnout",.sk:"Stiahnuť",.de:"Laden",.fr:"Télécharger",.es:"Descargar",.it:"Scarica",.pl:"Pobierz",.pt:"Baixar",.nl:"Download",.sv:"Hämta",.tr:"İndir",.uk:"Завантажити",.ja:"ダウンロード",.ko:"다운로드",.zh:"下载"], en: "Download") }
    var updateCheckFailed: String { t([.cs:"Kontrola se nezdařila",.sk:"Kontrola zlyhala",.de:"Prüfung fehlgeschlagen",.fr:"Échec de vérification",.es:"Error al comprobar",.it:"Controllo non riuscito",.pl:"Błąd sprawdzania",.pt:"Falha ao verificar",.nl:"Controle mislukt",.sv:"Kunde inte söka",.tr:"Kontrol başarısız",.uk:"Помилка перевірки",.ja:"確認に失敗しました",.ko:"업데이트 확인 실패",.zh:"检查更新失败"], en: "Update check failed") }
}
