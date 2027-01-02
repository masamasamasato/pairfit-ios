import SwiftUI
import UIKit

struct NotificationSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft = NotificationSettings.default
    @State private var errorMessage: String?
    @State private var showsSettingsButton = false

    var body: some View {
        NavigationStack {
            Form {
                Picker(NotificationConst.rowTitle, selection: $draft.mode) {
                    Text(NotificationConst.offTitle).tag(NotificationMode.off)
                    Text(NotificationConst.dailyTitle).tag(NotificationMode.daily)
                    Text(NotificationConst.weeklyTitle).tag(NotificationMode.weekly)
                }
                if draft.mode == .weekly {
                    Picker(NotificationConst.weekdayTitle, selection: $draft.weekday) {
                        ForEach(NotificationConst.minimumWeekday...NotificationConst.maximumWeekday, id: \.self) { weekday in
                            Text(NotificationConst.weekdayTitles[weekday - NotificationConst.minimumWeekday]).tag(weekday)
                        }
                    }
                }
                if draft.mode != .off {
                    DatePicker(
                        NotificationConst.timeTitle,
                        selection: timeSelection,
                        displayedComponents: .hourAndMinute
                    )
                    .environment(\.calendar, NotificationConst.calendar)
                    .environment(\.timeZone, NotificationConst.timeZone)
                }
                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                        .accessibilityIdentifier("notification_settings_error")
                }
                if showsSettingsButton {
                    Button(NotificationConst.openSettingsTitle) {
                        openSystemSettings()
                    }
                }
            }
            .navigationTitle(NotificationConst.rowTitle)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(NotificationConst.saveTitle) {
                        Task { await saveDraft() }
                    }
                }
            }
            .onAppear {
                draft = model.notificationSettings
            }
        }
    }

    private var timeSelection: Binding<Date> {
        Binding(
            get: { Self.date(hour: draft.hour, minute: draft.minute) },
            set: { date in
                let parts = NotificationConst.calendar.dateComponents([.hour, .minute], from: date)
                draft.hour = parts.hour ?? NotificationConst.defaultHour
                draft.minute = parts.minute ?? NotificationConst.defaultMinute
            }
        )
    }

    private func saveDraft() async {
        errorMessage = nil
        showsSettingsButton = false
        let result = await model.saveNotificationSettings(draft)
        switch result {
        case .applied:
            dismiss()
        case .permissionDenied:
            errorMessage = NotificationConst.permissionDenied
            showsSettingsButton = true
        case .permissionRequestFailed:
            errorMessage = NotificationConst.permissionRequestFailed
        case .scheduleFailed:
            errorMessage = NotificationConst.scheduleFailed
        case .cancelled:
            return
        }
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private static func date(hour: Int, minute: Int) -> Date {
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        return NotificationConst.calendar.date(from: components) ?? Date()
    }
}
