import SwiftUI

struct NotificationSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft = NotificationSettings.default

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
                    Stepper(value: $draft.hour, in: NotificationConst.minimumHour...NotificationConst.maximumHour) {
                        Text(NotificationConst.timeTitle + " " + NotificationSettings.timeText(hour: draft.hour, minute: draft.minute))
                    }
                    Stepper(value: $draft.minute, in: NotificationConst.minimumMinute...NotificationConst.maximumMinute) {
                        Text(NotificationSettings.timeText(hour: draft.hour, minute: draft.minute))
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
                        Task {
                            await model.saveNotificationSettings(draft)
                            dismiss()
                        }
                    }
                }
            }
            .onAppear {
                draft = model.notificationSettings
            }
        }
    }
}
