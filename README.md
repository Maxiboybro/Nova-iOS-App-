# Nova – native iPhone-App

Die App lädt live https://nova-leitstelle-zip.flinger.app – jedes Web-Update ist sofort in der App, ohne Neuinstallation.

## 1. Projekt zu GitHub bringen
1. Auf github.com ein neues (gerne privates) Repository anlegen, Branch **main**.
2. `nova-ios-app.zip` entpacken und den **Inhalt direkt ins Repo-Root** hochladen (package.json, ios/, www/, README.md, .gitignore und der Ordner **.github/workflows/build-ios-ipa.yml** müssen ganz oben liegen).
   Tipp: Versteckte Ordner wie .github am Mac mit Cmd+Shift+. sichtbar machen.

## 2. Nova.ipa bauen
1. Im Repo auf **Actions → Build iOS IPA → Run workflow** tippen.
2. Ca. 5–10 Minuten warten, bis ein grüner Haken erscheint.
3. Rechts auf **Releases → latest** gehen und **Nova.ipa** direkt herunterladen (nicht die gezippte Artifact-Datei).

## 3. Aufs iPhone installieren (kostenlos, mit deiner Apple-ID)
**Sideloadly (Mac/PC, am einfachsten):**
1. Sideloadly installieren, iPhone per Kabel verbinden und „Vertrauen“ tippen.
2. Nova.ipa ins Fenster ziehen, Apple-ID eingeben, **Start**.

**AltStore:** AltServer am Computer installieren → AltStore aufs iPhone → in AltStore **My Apps → „+“** → Nova.ipa wählen.

**SideStore:** SideStore einmal einrichten (Anleitung auf sidestore.io) → **„+“** → Nova.ipa wählen. Erneuern klappt danach ohne Computer.

## 4. Auf dem iPhone freischalten
1. **Einstellungen → Allgemein → VPN & Geräteverwaltung** → deine Apple-ID → **Vertrauen**.
2. **Einstellungen → Datenschutz & Sicherheit → Entwicklermodus** einschalten (der Punkt taucht erst **nach** der ersten Installation auf), iPhone neu starten, bestätigen.
3. Nova öffnen und Mitteilungen, Kalender, Erinnerungen usw. erlauben.

## Gut zu wissen
- Kostenlose Apple-ID: max. **3 Apps** gleichzeitig, Signatur gilt **7 Tage**. AltStore/SideStore erneuern automatisch (Auto-Refresh), bei Sideloadly einfach erneut installieren.
- Neue Web-Funktionen kommen automatisch – neu bauen musst du nur bei Änderungen am nativen Teil.

## Natives iOS 26 Liquid Glass
- Die App nutzt auf **iOS 26+** Apples echtes natives **Liquid Glass** (`UIGlassEffect` + `UIGlassContainerEffect` mit `isInteractive = true`) für das schwebende Schnell-Dock sowie native System-Sheets (`UIDesignRequiresCompatibility = false`).
- Der GitHub-Actions-Workflow läuft auf **macos-26** (Xcode 26 / iOS 26 SDK), damit echtes Liquid Glass direkt in `Nova.ipa` kompiliert wird.
- Auf älteren iOS-Versionen (iOS 16–25) oder älterem Xcode greift automatisch ein eleganter Dark-Blur-Fallback (`systemUltraThinMaterialDark`).
