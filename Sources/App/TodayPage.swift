import SwiftUI

/// Everything for the day in one place: what is playing, timers, events, the weather, notifications, what you copied, the volume of each app and the quick tools. All of it is built only while the page is open.
struct TodayPage: View {
    @ObservedObject var t = Tools.shared
    @Namespace private var space
    var body: some View {
        Scroll {
            Head(t: "Today")
            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 14) {
                    tile("Playing", .now) { NowTab(space: space) }
                    tile("Timer", .timer) { TimerTab() }
                    tile(nil, .inbox) { InboxTab(seen: true) }
                    if t.has(.mixer) { tile(nil, .mixer) { MixerTab() } }
                }.frame(maxWidth: .infinity)
                VStack(spacing: 14) {
                    tile(nil, .calendar) { CalendarTab() }
                    if t.has(.weather) { tile(nil, .weather) { WeatherTab() } }
                    Pane { ClipsTab().frame(height: Prefs.shared.clipboardOn && !Clipboard.shared.clips.isEmpty ? 220 : 64, alignment: .top) }
                    tile("Quick tools", .tools) { ToolsTab(close: {}) }
                }.frame(maxWidth: .infinity)
            }
        }
    }
    private func tile<C: View>(_ name: String?, _ p: NotchModel.Tab, @ViewBuilder _ c: @escaping () -> C) -> some View {
        Pane { if let n = name { PageHead(n) }; c().frame(minHeight: p == .inbox || p == .calendar ? nil : Island.page(p), alignment: .top) }
    }
}
/// One dark card on the Today page.
private struct Pane<C: View>: View {
    @ViewBuilder let c: () -> C
    var body: some View { VStack(alignment: .leading, spacing: 10, content: c).padding(18).frame(maxWidth: .infinity, alignment: .topLeading).foregroundStyle(Theme.ink).card().environment(\.colorScheme, .dark) }
}
