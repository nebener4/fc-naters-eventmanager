# FC Naters – Eventmanager

Rot-weisses Helferportal für den FC Naters Oberwallis. Version 1.0

## 1. Was du brauchst

- GitHub-Konto: https://github.com
- Supabase-Konto: https://supabase.com/dashboard
- Entpackte ZIP-Datei
- Texteditor, z. B. Visual Studio Code oder Editor (Windows)

Die Website läuft statisch auf GitHub Pages. Supabase speichert die Events, Schichten, Anmeldungen und individuellen Admin-Konten zentral. Du benötigst keinen eigenen Server und musst nichts kompilieren. Die kostenlosen Tarife sind für kleine Projekte gedacht; prüfe die aktuellen Limits und mögliche Inaktivitätspausen.

## 2. Projektstruktur

```
FC-Naters-Eventmanager/
  README.md              Diese Anleitung
  schema.sql             Datenbank einrichten (einmalig)
  docs/
    index.html           Einstieg
    style.css            Rot-weisses Design
    app.js               App-Logik
    config.js            Supabase-Verbindung (hier bearbeitest du 2 Werte)
    .nojekyll            GitHub Pages
    assets/logo.svg       Dein bereitgestelltes Vereinslogo
```

## 3. Supabase einrichten (zuerst!)

1. Melde dich unter https://supabase.com/dashboard an.
2. Erstelle ein **neues Projekt**. Name z. B. `fc-naters-eventmanager`. Wähle möglichst eine passende europäische Region. Lege ein starkes Datenbankpasswort fest und bewahre es privat auf.
3. Warte, bis das Projekt bereit ist.
4. Öffne links **SQL Editor** und erstelle eine neue Query.
5. Öffne die lokale Datei `schema.sql` in einem Texteditor. Kopiere den gesamten Inhalt in den SQL Editor und klicke **Run**.
6. Die Ausführung sollte erfolgreich sein. Damit sind alle Tabellen, Funktionen und Berechtigungen eingerichtet. Die Datei ist für eine leere Datenbank bestimmt; nicht erneut auf einer bereits eingerichteten Datenbank ausführen.
7. Öffne **Authentication → Providers / Sign In** bzw. die Auth-Konfiguration. Stelle sicher, dass E-Mail/Passwort aktiviert ist. Deaktiviere öffentliche Benutzerregistrierung (Allow new users to sign up). Je nach Dashboard-Version heissen die Menüs etwas anders.
8. Öffne **Authentication → Users** und erstelle über **Add user → Create new user** ein Konto pro Administrator, jeweils mit dessen E-Mail-Adresse und starkem eigenem Passwort. Bestätige die E-Mail bei der Erstellung, wenn die Option angeboten wird. Versende Passwörter nicht öffentlich.

### Administrator berechtigen

Ein angelegtes Auth-Konto erhält NICHT automatisch Administratorrechte. Für jedes Admin-Konto musst du es zusätzlich in der Datenbank freigeben.

Öffne erneut **SQL Editor**, erstelle eine neue Query und führe Folgendes aus. Ersetze die Beispieladresse durch die tatsächliche E-Mail-Adresse:

```sql
insert into public.fc_admins (user_id)
select id from auth.users where lower(email)=lower('admin@example.ch')
on conflict do nothing;
```

Wenn kein Konto mit dieser Adresse existiert, wird nichts eingefügt. Prüfe in **Table Editor → fc_admins**, ob der Benutzer angelegt wurde. Wiederhole den Schritt für jeden Administrator.

Admin-Zugang entziehen:

```sql
delete from public.fc_admins
where user_id in (
  select id from auth.users where lower(email)=lower('admin@example.ch')
);
```

Die Rechte werden serverseitig bei jedem Admin-Aufruf überprüft. Bei vergessenen Passwörtern kann der Projektverantwortliche über Supabase die Benutzerverwaltung bzw. den Auth-Passwortreset nutzen. Die App enthält bewusst keine öffentliche Admin-Registrierung oder Passwortreset-Seite.

### Projekt-URL und öffentlicher API-Key

1. Klicke im Projekt auf **Connect**, oder öffne **Project Settings → API Keys**.
2. Kopiere die Project URL, z. B. `https://abcdefgh.supabase.co`.
3. Kopiere den **Publishable Key** (beginnt mit `sb_publishable_`) oder den älteren **anon public** Key.
4. Öffne lokal `docs/config.js`. Ersetze die zwei Platzhalter, ohne die Anführungszeichen zu löschen:

```javascript
window.FC_CONFIG = {
  url: "https://abcdefgh.supabase.co",
  key: "sb_publishable_DEIN_ECHTER_KEY"
};
```

**Wichtig:** Niemals den Secret Key, service_role Key, Datenbankpasswort oder Zugangsdaten in GitHub hochladen. Der Publishable/anon Key ist für Browser gedacht; die Datenbank schützt den Zugriff über gesperrte Tabellen und gezielte SQL-Funktionen.

## 4. GitHub Pages veröffentlichen

1. Gehe zu https://github.com/new.
2. Repository name: `fc-naters-eventmanager`. Wähle **Public**, wenn du GitHub Free mit Pages verwendest. Erstelle das Repository.
3. Öffne das Repository und wähle **Add file → Upload files** (bei leerem Repository: „uploading an existing file“).
4. Ziehe den Inhalt des entpackten Ordners `FC-Naters-Eventmanager` hinein: den ganzen Ordner **docs**, die Datei **schema.sql** und **README.md**. Nicht die ZIP-Datei und nicht einen zusätzlichen übergeordneten Ordner hochladen. Der Ordner docs muss direkt auf Repository-Ebene liegen.
5. Prüfe, dass GitHub die Dateien `docs/index.html`, `docs/config.js`, `docs/app.js`, `docs/style.css` und `docs/assets/logo.svg` anzeigt. Falls die Upload-Oberfläche `.nojekyll` auslässt, kannst du die leere Datei über Add file → Create new file mit dem Namen `docs/.nojekyll` erstellen.
6. Klicke **Commit changes**.
7. Gehe zu **Settings → Pages**.
8. Bei **Build and deployment → Source** wähle **Deploy from a branch**.
9. Wähle Branch **main** (bzw. den vorhandenen Hauptbranch), Ordner **/docs**, dann **Save**.
10. Warte einige Minuten. Unter Pages erscheint der Link zur veröffentlichten Website. Beispiel: `https://DEIN-BENUTZERNAME.github.io/fc-naters-eventmanager/`.
11. Stelle sicher, dass HTTPS aktiv ist. Öffne den Link.

GitHub-Dokumentation: https://docs.github.com/en/pages/getting-started-with-github-pages/configuring-a-publishing-source-for-your-github-pages-site

Supabase API-Keys: https://supabase.com/docs/guides/getting-started/api-keys

## 5. Event erstellen

1. Öffne die GitHub-Pages-Adresse und klicke **Adminbereich** (Direktlink: `?admin=1` hinter der Adresse).
2. Melde dich mit deinem persönlichen Admin-Konto an.
3. Klicke **+ Neues Event**, trage Name, Ort, Hintergrundinformationen, ersten und letzten Tag sowie optional die Anmeldefrist ein. Alle Uhrzeiten werden als Schweizer Zeit (Europe/Zurich) interpretiert.
4. Speichere das Event. Es ist zunächst ein Entwurf.
5. Klicke **+ Schicht**. Lege den Namen (z. B. Grillstand), Aufgaben, Beginn, Ende und die benötigte Helferzahl fest.
6. Wiederhole das für alle Schichten. Die Schichten können sich über mehrere Tage erstrecken. Ein Einsatz über Mitternacht benötigt ein entsprechendes Enddatum innerhalb des Eventzeitraums.
7. Klicke **Veröffentlichen**. Kopiere den öffentlichen Eventlink und verteile ihn über WhatsApp, Mail oder die Vereinskanäle.
8. Über **Aktualisieren** siehst du die aktuellen Anmeldungen. Die Seite aktualisiert sich nicht automatisch.
9. Du kannst Helfer manuell hinzufügen, abmelden und einen CSV-Export öffnen (Excel, Semikolon-Trennung, UTF-8).
10. Nach der Anmeldefrist sind öffentliche Buchungen automatisch gesperrt. Administratoren können weiterhin manuell eintragen. Eine Veröffentlichung kann jederzeit aufgehoben werden.

Hinweis: Die Schichtzeit ist bei bestehenden Anmeldungen gesperrt, damit nicht versehentlich Überschneidungen entstehen. Für Zeitänderungen zuerst die betroffenen Helfer kontaktieren und abmelden. Das Löschen eines Events entfernt sämtliche Schichten und Anmeldungen unwiderruflich.

## 6. So funktioniert der öffentliche Link

- Ohne Konto oder Passwort öffnen.
- Event und freie Plätze ansehen. Die Namen der eingetragenen Helfer, nicht aber ihre Telefonnummern, sind für alle mit Link sichtbar.
- Eine oder mehrere noch offene Schichten wählen. Sich zeitlich überschneidende Schichten sind nicht möglich. Anhand der normalisierten Telefonnummer prüft die Datenbank auch bestehende Anmeldungen eventübergreifend.
- Vorname, Nachname und Telefonnummer sowie Zustimmung zur Namensanzeige eingeben, Anmeldung absenden.
- Anschliessend **Alle Schichten zum Kalender hinzufügen** wählen. Die ICS-Datei enthält pro Einsatz einen Kalendereintrag inklusive Ort, Beschreibung und Erinnerung 24 Stunden vor Beginn.
- iPhone: Datei öffnen (ggf. in Dateien/über Teilen) und in Kalender importieren. Android/Samsung: Datei öffnen, mit Kalender-App importieren; falls die App keinen Dateimport anbietet, Google Kalender im Browser importieren und synchronisieren. Outlook: ICS-Datei öffnen und speichern.
- Die tatsächliche Übernahme des Alarms hängt von Kalender-App, Importweg und Benachrichtigungseinstellungen ab. Bitte nach dem Import prüfen.
- Kalenderdateien sind Momentaufnahmen; spätere Admin-Änderungen aktualisieren bestehende Kalendereinträge nicht. Keine SMS oder E-Mail-Erinnerungen.

## 7. Test vor dem Verteilen

- Öffne `?demo=1` für eine unverbindliche Demo ohne Datenbank und ohne Datenspeicherung.
- Erstelle danach ein echtes Testevent mit zwei überlappenden Schichten und einer Schicht mit nur einem Platz. 
- Veröffentliche es und öffne den Link in einem privaten Browserfenster.
- Buche mit fiktiven Testdaten: zwei nicht überlappende Schichten müssen funktionieren; zwei überlappende müssen abgelehnt werden.
- Versuche denselben letzten Platz in einem zweiten Browser zu belegen. Der Server darf nur eine Buchung zulassen.
- Prüfe, dass im öffentlichen Bereich die Namen, aber keine Telefonnummern angezeigt werden.
- Prüfe nach Ablauf einer Test-Anmeldefrist, dass öffentliche Anmeldungen nicht mehr möglich sind.
- Lade die ICS-Datei herunter und prüfe Uhrzeit, Ort, Erinnerung. Teste auf iPhone und Samsung.
- Melde dich mit einem zweiten berechtigten und einem nicht berechtigten Konto an.
- Entferne die Testdaten bzw. das Testevent.

## 8. Datenschutz und Betrieb

- Die Eventlinks sind zufällige UUID-Links, nicht passwortgeschützt. Wer den Link kennt, kann die Veranstaltung und Namen sehen; Links können weitergeleitet werden. Bitte teile sie nur an die vorgesehenen Personen. Die Namensanzeige muss mit den Helfern vereinbart werden.
- Die App bietet keine Identitäts-/SMS-Verifikation und kein CAPTCHA. Personen mit Link können daher auch falsche Namen/Nummern eingeben. Für grosse oder öffentlich beworbene Events ist ein zusätzlicher Missbrauchsschutz empfehlenswert.
- Die Telefonnummern werden nur im geschützten Adminbereich und CSV-Export ausgegeben. Die öffentlichen Funktionen geben keine Telefonnummern zurück. Keine echten Helferlisten in GitHub ablegen.
- Admin-Konten nur an berechtigte Personen vergeben, keine gemeinsamen Passwörter. Anmeldungen nach Ablauf der benötigten Aufbewahrungszeit löschen. Informiere Helfer über Zweck, Ansprechpartner, Aufbewahrung und ihre Rechte; prüfe die Vorgaben deines Vereins.
- Kostenlose Hosting-/Datenbanklimits können sich ändern. Backups und Verfügbarkeit im Supabase Dashboard prüfen.
- Bei einer späteren Aktualisierung der App nur die Webdateien überschreiben; die Datenbank nicht neu initialisieren.
- Am Tag der Zeitumstellung im Herbst wird für eine doppelt vorkommende lokale Uhrzeit die erste (Sommerzeit-)Instanz verwendet. Nicht existente Uhrzeiten beim Wechsel im Frühjahr werden abgelehnt.

## 9. Technische Hinweise

Die Datenbank arbeitet mit RLS, entzogenen direkten Tabellenrechten und überprüften RPC-Funktionen. Eine Transaktionssperre serialisiert gleichzeitig eintreffende Buchungen und administrative Änderungen. Keine Buchung ist erfolgreich, bevor der Server bestätigt hat. Name und Telefonnummer werden nicht im Browser gespeichert; nur die Admin-Sitzung bleibt im Session Storage des Tabs.

Die Oberfläche benötigt keine externen Bibliotheken. Vor Livebetrieb muss die Supabase-Konfiguration durch den Betreiber eingerichtet und die Testliste oben durchgeführt werden.
