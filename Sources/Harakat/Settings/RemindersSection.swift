import HarakatCore
import SwiftUI
import UIKit

struct RemindersSection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var isRefused = false
    @State private var isExampleSent = false

    var body: some View {
        Section {
            Toggle("Daily reminder", isOn: isOn)
            if isRefused {
                Text("Notifications are off for Harakat in iPhone Settings.").foregroundStyle(.secondary)
                Button("Open iPhone Settings", systemImage: "gear") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                }
            } else if model.preferences.reminder != nil {
                DatePicker("Time", selection: time, displayedComponents: .hourAndMinute)
                Button("Send an example", systemImage: "bell") {
                    model.sendExampleReminder()
                    isExampleSent = true
                }
                if isExampleSent {
                    Text("Lock your iPhone now. It arrives in 5 seconds.").foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Reminders and widgets")
        } footer: {
            Text("You only hear from Harakat on days when a reading is due, and it stops after two weeks if you don’t open the app. To add a widget, hold an empty spot on your Home Screen or Lock Screen.")
        }
        .task(id: scenePhase) {
            guard isRefused || model.preferences.reminder != nil else { return }
            isRefused = await model.reminders?.isRefused() ?? false
        }
    }

    private var isOn: Binding<Bool> {
        Binding { model.preferences.reminder != nil } set: { isOn in
            isExampleSent = false
            guard isOn else {
                isRefused = false
                return model.updatePreferences { $0.reminder = nil }
            }
            Task {
                let isAllowed = await model.reminders?.askPermission() ?? false
                isRefused = !isAllowed
                if isAllowed { model.updatePreferences { $0.reminder = .evening } }
            }
        }
    }

    private var time: Binding<Date> {
        Binding {
            let time = model.preferences.reminder ?? .evening
            return Calendar.current.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: .now) ?? .now
        } set: { date in
            let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
            model.updatePreferences { $0.reminder = ReminderTime(hour: parts.hour ?? 19, minute: parts.minute ?? 0) }
        }
    }
}
