import Foundation
import UIKit
import UserNotifications
import EventKit
import Contacts
import Capacitor

@objc(NovaNativePlugin)
public class NovaNativePlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "NovaNativePlugin"
    public let jsName = "NovaNative"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "getStatus", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "setTimer", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "setAlarm", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "listTimers", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "cancelTimer", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "listCalendarEvents", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "createCalendarEvent", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "deleteCalendarEvent", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "listReminders", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "createReminder", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "completeReminder", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "searchContacts", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "haptic", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "share", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getLiquidGlassCapabilities", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "setLiquidGlassDock", returnType: CAPPluginReturnPromise)
    ]

    private let eventStore = EKEventStore()
    private let contactStore = CNContactStore()

    private func formatISO(_ date: Date) -> String {
        let fmt = ISO8601DateFormatter()
        fmt.formatOptions = [.withInternetDateTime]
        return fmt.string(from: date)
    }

    private func parseISO(_ value: String) -> Date? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let isoFrac = ISO8601DateFormatter()
        isoFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = isoFrac.date(from: trimmed) { return d }

        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        if let d = iso.date(from: trimmed) { return d }

        let localFormats = [
            "yyyy-MM-dd'T'HH:mm:ss",
            "yyyy-MM-dd'T'HH:mm",
            "yyyy-MM-dd HH:mm:ss",
            "yyyy-MM-dd HH:mm",
            "yyyy-MM-dd"
        ]
        for format in localFormats {
            let df = DateFormatter()
            df.locale = Locale(identifier: "en_US_POSIX")
            df.timeZone = TimeZone.current
            df.dateFormat = format
            if let d = df.date(from: trimmed) { return d }
        }
        return nil
    }

    // MARK: - Status

    @objc public func getStatus(_ call: CAPPluginCall) {
        call.resolve([
            "native": true,
            "platform": "ios",
            "version": "1.0",
            "capabilities": ["timer", "alarm", "calendar", "reminders", "contacts", "haptics", "share", "liquidGlass"]
        ])
    }

    // MARK: - Timers & Alarms (UserNotifications)

    private func requestNotificationPermission(completion: @escaping (Bool, Error?) -> Void) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            completion(granted, error)
        }
    }

    @objc public func setTimer(_ call: CAPPluginCall) {
        let rawSeconds = call.getInt("seconds") ?? 60
        let seconds = max(1, rawSeconds)
        let title = (call.getString("title") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let displayTitle = title.isEmpty ? "Nova Timer" : title

        requestNotificationPermission { granted, error in
            if let error = error {
                call.reject("Benachrichtigungsfehler: \(error.localizedDescription)")
                return
            }
            guard granted else {
                call.reject("Keine Berechtigung für Mitteilungen erteilt.")
                return
            }

            let id = "nova-timer-\(UUID().uuidString)"
            let content = UNMutableNotificationContent()
            content.title = "⏱️ \(displayTitle)"
            content.body = "Dein Timer (\(displayTitle)) ist abgelaufen!"
            content.sound = .default
            if #available(iOS 15.0, *) {
                content.interruptionLevel = .timeSensitive
            }

            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(seconds), repeats: false)
            let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
            let firesAt = Date().addingTimeInterval(TimeInterval(seconds))

            UNUserNotificationCenter.current().add(request) { addError in
                if let addError = addError {
                    call.reject("Timer konnte nicht geplant werden: \(addError.localizedDescription)")
                } else {
                    call.resolve([
                        "ok": true,
                        "id": id,
                        "title": displayTitle,
                        "seconds": seconds,
                        "firesAt": self.formatISO(firesAt)
                    ])
                }
            }
        }
    }

    @objc public func setAlarm(_ call: CAPPluginCall) {
        guard let hour = call.getInt("hour"), let minute = call.getInt("minute"),
              (0...23).contains(hour), (0...59).contains(minute) else {
            call.reject("Ungültige Uhrzeit (hour 0–23, minute 0–59 erforderlich).")
            return
        }
        let title = (call.getString("title") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let displayTitle = title.isEmpty ? "Nova Wecker" : title

        requestNotificationPermission { granted, error in
            if let error = error {
                call.reject("Benachrichtigungsfehler: \(error.localizedDescription)")
                return
            }
            guard granted else {
                call.reject("Keine Berechtigung für Mitteilungen erteilt.")
                return
            }

            let id = "nova-alarm-\(UUID().uuidString)"
            let content = UNMutableNotificationContent()
            content.title = "⏰ \(displayTitle)"
            content.body = String(format: "Wecker für %02d:%02d Uhr", hour, minute)
            content.sound = .default
            if #available(iOS 15.0, *) {
                content.interruptionLevel = .timeSensitive
            }

            var comps = DateComponents()
            comps.hour = hour
            comps.minute = minute
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)

            UNUserNotificationCenter.current().add(request) { addError in
                if let addError = addError {
                    call.reject("Wecker konnte nicht gestellt werden: \(addError.localizedDescription)")
                } else {
                    call.resolve([
                        "ok": true,
                        "id": id,
                        "title": displayTitle,
                        "hour": hour,
                        "minute": minute
                    ])
                }
            }
        }
    }

    @objc public func listTimers(_ call: CAPPluginCall) {
        UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
            let list: [[String: Any]] = requests.map { req in
                var nextDateStr = ""
                if let t = req.trigger as? UNTimeIntervalNotificationTrigger, let d = t.nextTriggerDate() {
                    nextDateStr = self.formatISO(d)
                } else if let c = req.trigger as? UNCalendarNotificationTrigger, let d = c.nextTriggerDate() {
                    nextDateStr = self.formatISO(d)
                }
                return [
                    "id": req.identifier,
                    "title": req.content.title,
                    "body": req.content.body,
                    "nextTriggerDate": nextDateStr
                ]
            }
            call.resolve(["timers": list])
        }
    }

    @objc public func cancelTimer(_ call: CAPPluginCall) {
        let cancelAll = call.getBool("all") ?? false
        let id = call.getString("id")
        let center = UNUserNotificationCenter.current()

        if cancelAll {
            center.removeAllPendingNotificationRequests()
            call.resolve(["ok": true, "all": true])
        } else if let id = id, !id.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: [id])
            call.resolve(["ok": true, "id": id])
        } else {
            call.reject("Bitte id oder all: true angeben.")
        }
    }

    // MARK: - iPhone Calendar (EventKit)

    private func requestCalendarAccess(completion: @escaping (Bool, Error?) -> Void) {
        if #available(iOS 17.0, *) {
            eventStore.requestFullAccessToEvents { granted, error in
                completion(granted, error)
            }
        } else {
            eventStore.requestAccess(to: .event) { granted, error in
                completion(granted, error)
            }
        }
    }

    @objc public func listCalendarEvents(_ call: CAPPluginCall) {
        let days = min(60, max(1, call.getInt("days") ?? 7))
        requestCalendarAccess { granted, error in
            if let error = error {
                call.reject("Kalenderfehler: \(error.localizedDescription)")
                return
            }
            guard granted else {
                call.reject("Kein Zugriff auf den iPhone-Kalender erteilt.")
                return
            }

            let startDate = Calendar.current.startOfDay(for: Date())
            guard let endDate = Calendar.current.date(byAdding: .day, value: days, to: startDate) else {
                call.reject("Datumsbereich konnte nicht berechnet werden.")
                return
            }

            let predicate = self.eventStore.predicateForEvents(withStart: startDate, end: endDate, calendars: nil)
            let events = self.eventStore.events(matching: predicate).sorted { $0.startDate < $1.startDate }

            let mapped: [[String: Any]] = events.map { ev in
                return [
                    "id": ev.eventIdentifier ?? "",
                    "title": ev.title ?? "(Ohne Titel)",
                    "start": self.formatISO(ev.startDate),
                    "end": self.formatISO(ev.endDate),
                    "allDay": ev.isAllDay,
                    "location": ev.location ?? "",
                    "calendar": ev.calendar?.title ?? ""
                ]
            }
            call.resolve(["events": mapped])
        }
    }

    @objc public func createCalendarEvent(_ call: CAPPluginCall) {
        guard let title = call.getString("title")?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty else {
            call.reject("Titel für den Termin fehlt.")
            return
        }
        guard let startStr = call.getString("start"), let startDate = parseISO(startStr) else {
            call.reject("Ungültiges Startdatum (ISO8601 erforderlich).")
            return
        }
        let endDate: Date
        if let endStr = call.getString("end"), let parsedEnd = parseISO(endStr), parsedEnd > startDate {
            endDate = parsedEnd
        } else {
            endDate = startDate.addingTimeInterval(3600)
        }
        let location = call.getString("location")
        let notes = call.getString("notes")

        requestCalendarAccess { granted, error in
            if let error = error {
                call.reject("Kalenderfehler: \(error.localizedDescription)")
                return
            }
            guard granted else {
                call.reject("Kein Zugriff auf den iPhone-Kalender erteilt.")
                return
            }

            let event = EKEvent(eventStore: self.eventStore)
            event.title = title
            event.startDate = startDate
            event.endDate = endDate
            if let location = location, !location.isEmpty { event.location = location }
            if let notes = notes, !notes.isEmpty { event.notes = notes }
            event.calendar = self.eventStore.defaultCalendarForNewEvents

            do {
                try self.eventStore.save(event, span: .thisEvent)
                call.resolve([
                    "ok": true,
                    "id": event.eventIdentifier ?? "",
                    "title": title,
                    "start": self.formatISO(startDate),
                    "end": self.formatISO(endDate)
                ])
            } catch {
                call.reject("Termin konnte nicht gespeichert werden: \(error.localizedDescription)")
            }
        }
    }

    @objc public func deleteCalendarEvent(_ call: CAPPluginCall) {
        guard let id = call.getString("id"), !id.isEmpty else {
            call.reject("Termin-ID fehlt.")
            return
        }
        requestCalendarAccess { granted, error in
            if let error = error {
                call.reject("Kalenderfehler: \(error.localizedDescription)")
                return
            }
            guard granted else {
                call.reject("Kein Zugriff auf den iPhone-Kalender erteilt.")
                return
            }
            guard let event = self.eventStore.event(withIdentifier: id) else {
                call.reject("Termin wurde nicht gefunden.")
                return
            }
            do {
                try self.eventStore.remove(event, span: .thisEvent)
                call.resolve(["ok": true, "id": id])
            } catch {
                call.reject("Termin konnte nicht gelöscht werden: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - iPhone Reminders (EventKit)

    private func requestRemindersAccess(completion: @escaping (Bool, Error?) -> Void) {
        if #available(iOS 17.0, *) {
            eventStore.requestFullAccessToReminders { granted, error in
                completion(granted, error)
            }
        } else {
            eventStore.requestAccess(to: .reminder) { granted, error in
                completion(granted, error)
            }
        }
    }

    @objc public func listReminders(_ call: CAPPluginCall) {
        let includeCompleted = call.getBool("includeCompleted") ?? false
        requestRemindersAccess { granted, error in
            if let error = error {
                call.reject("Erinnerungen-Fehler: \(error.localizedDescription)")
                return
            }
            guard granted else {
                call.reject("Kein Zugriff auf Apple Erinnerungen erteilt.")
                return
            }

            let predicate = includeCompleted
                ? self.eventStore.predicateForReminders(in: nil)
                : self.eventStore.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)

            self.eventStore.fetchReminders(matching: predicate) { reminders in
                let mapped: [[String: Any]] = (reminders ?? []).map { rem in
                    var dueStr = ""
                    if let comps = rem.dueDateComponents, let date = Calendar.current.date(from: comps) {
                        dueStr = self.formatISO(date)
                    }
                    return [
                        "id": rem.calendarItemIdentifier,
                        "title": rem.title ?? "(Ohne Titel)",
                        "completed": rem.isCompleted,
                        "dueDate": dueStr,
                        "list": rem.calendar?.title ?? ""
                    ]
                }
                call.resolve(["reminders": mapped])
            }
        }
    }

    @objc public func createReminder(_ call: CAPPluginCall) {
        guard let title = call.getString("title")?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty else {
            call.reject("Titel für die Erinnerung fehlt.")
            return
        }
        let dueStr = call.getString("dueDate")
        let notes = call.getString("notes")

        requestRemindersAccess { granted, error in
            if let error = error {
                call.reject("Erinnerungen-Fehler: \(error.localizedDescription)")
                return
            }
            guard granted else {
                call.reject("Kein Zugriff auf Apple Erinnerungen erteilt.")
                return
            }

            let reminder = EKReminder(eventStore: self.eventStore)
            reminder.title = title
            if let notes = notes, !notes.isEmpty { reminder.notes = notes }
            if let dueStr = dueStr, !dueStr.isEmpty, let dueDate = self.parseISO(dueStr) {
                reminder.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: dueDate)
            }
            reminder.calendar = self.eventStore.defaultCalendarForNewReminders()

            do {
                try self.eventStore.save(reminder, commit: true)
                call.resolve([
                    "ok": true,
                    "id": reminder.calendarItemIdentifier,
                    "title": title
                ])
            } catch {
                call.reject("Erinnerung konnte nicht gespeichert werden: \(error.localizedDescription)")
            }
        }
    }

    @objc public func completeReminder(_ call: CAPPluginCall) {
        guard let id = call.getString("id"), !id.isEmpty else {
            call.reject("Erinnerungs-ID fehlt.")
            return
        }
        requestRemindersAccess { granted, error in
            if let error = error {
                call.reject("Erinnerungen-Fehler: \(error.localizedDescription)")
                return
            }
            guard granted else {
                call.reject("Kein Zugriff auf Apple Erinnerungen erteilt.")
                return
            }
            guard let item = self.eventStore.calendarItem(withIdentifier: id) as? EKReminder else {
                call.reject("Erinnerung wurde nicht gefunden.")
                return
            }
            item.isCompleted = true
            do {
                try self.eventStore.save(item, commit: true)
                call.resolve(["ok": true, "id": id])
            } catch {
                call.reject("Erinnerung konnte nicht abgehakt werden: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - iPhone Contacts (Contacts)

    @objc public func searchContacts(_ call: CAPPluginCall) {
        let query = (call.getString("query") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        contactStore.requestAccess(for: .contacts) { granted, error in
            if let error = error {
                call.reject("Kontakte-Fehler: \(error.localizedDescription)")
                return
            }
            guard granted else {
                call.reject("Kein Zugriff auf Kontakte erteilt.")
                return
            }

            let keys: [CNKeyDescriptor] = [
                CNContactGivenNameKey as CNKeyDescriptor,
                CNContactFamilyNameKey as CNKeyDescriptor,
                CNContactOrganizationNameKey as CNKeyDescriptor,
                CNContactPhoneNumbersKey as CNKeyDescriptor,
                CNContactEmailAddressesKey as CNKeyDescriptor
            ]

            do {
                var contacts: [CNContact] = []
                if !query.isEmpty {
                    let predicate = CNContact.predicateForContacts(matchingName: query)
                    contacts = try self.contactStore.unifiedContacts(matching: predicate, keysToFetch: keys)
                } else {
                    let req = CNContactFetchRequest(keysToFetch: keys)
                    try self.contactStore.enumerateContacts(with: req) { contact, stop in
                        contacts.append(contact)
                        if contacts.count >= 15 { stop.pointee = true }
                    }
                }

                let mapped: [[String: Any]] = contacts.prefix(15).map { c in
                    let fullName = [c.givenName, c.familyName].filter { !$0.isEmpty }.joined(separator: " ")
                    let displayName = fullName.isEmpty ? c.organizationName : fullName
                    let phones = c.phoneNumbers.map { $0.value.stringValue }
                    let emails = c.emailAddresses.map { String($0.value) }
                    return [
                        "name": displayName,
                        "phones": phones,
                        "emails": emails
                    ]
                }
                call.resolve(["contacts": mapped])
            } catch {
                call.reject("Kontaktsuche fehlgeschlagen: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - Haptics & Share (UIKit)

    @objc public func haptic(_ call: CAPPluginCall) {
        let style = (call.getString("style") ?? "medium").lowercased()
        DispatchQueue.main.async {
            if style == "success" {
                let gen = UINotificationFeedbackGenerator()
                gen.prepare()
                gen.notificationOccurred(.success)
            } else {
                let impactStyle: UIImpactFeedbackGenerator.FeedbackStyle
                switch style {
                case "light": impactStyle = .light
                case "heavy": impactStyle = .heavy
                default: impactStyle = .medium
                }
                let gen = UIImpactFeedbackGenerator(style: impactStyle)
                gen.prepare()
                gen.impactOccurred()
            }
            call.resolve(["ok": true, "style": style])
        }
    }

    @objc public func share(_ call: CAPPluginCall) {
        let text = call.getString("text")
        let urlStr = call.getString("url")
        var items: [Any] = []
        if let text = text, !text.isEmpty { items.append(text) }
        if let urlStr = urlStr, let url = URL(string: urlStr) { items.append(url) }

        guard !items.isEmpty else {
            call.reject("Nichts zum Teilen angegeben (text oder url).")
            return
        }

        DispatchQueue.main.async {
            guard let vc = self.bridge?.viewController else {
                call.reject("Kein aktiver ViewController gefunden.")
                return
            }
            let activityVC = UIActivityViewController(activityItems: items, applicationActivities: nil)
            if let popover = activityVC.popoverPresentationController {
                popover.sourceView = vc.view
                popover.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.midY, width: 0, height: 0)
                popover.permittedArrowDirections = []
            }
            vc.present(activityVC, animated: true) {
                call.resolve(["ok": true])
            }
        }
    }

    // MARK: - iOS 26 Native Liquid Glass

    @objc public func getLiquidGlassCapabilities(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            let iosVersion = UIDevice.current.systemVersion
            let nativeActive = NovaLiquidGlassDockView.isRealLiquidGlassAvailable
            #if compiler(>=6.2)
            let sdkBuiltWithIOS26 = true
            #else
            let sdkBuiltWithIOS26 = false
            #endif
            call.resolve([
                "supported": nativeActive,
                "iosVersion": iosVersion,
                "nativeGlassActive": nativeActive,
                "sdkBuiltWithIOS26": sdkBuiltWithIOS26
            ])
        }
    }

    @objc public func setLiquidGlassDock(_ call: CAPPluginCall) {
        let visible = call.getBool("visible")
        let style = call.getString("style")
        DispatchQueue.main.async {
            guard let vc = self.bridge?.viewController as? NovaBridgeViewController else {
                call.reject("NovaBridgeViewController ist nicht aktiv.")
                return
            }
            let state = vc.setLiquidGlassDock(visible: visible, style: style)
            call.resolve([
                "ok": true,
                "visible": state.visible,
                "style": state.style,
                "nativeGlassActive": vc.isNativeLiquidGlassActive
            ])
        }
    }
}
