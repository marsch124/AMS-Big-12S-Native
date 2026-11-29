import SwiftUI
import WidgetKit
import ActivityKit
import AppIntents

private let coral = Color(red: 0.85, green: 0.35, blue: 0.19)

@main
struct BigWidgets: WidgetBundle {
    var body: some Widget {
        CravingControl()
        CravingLiveActivity()
    }
}

/// Lock Screen / Control Center button.
struct CravingControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "io.github.marsch124.amsbig12s.craving") {
            ControlWidgetButton(action: OpenCravingIntent()) {
                Label("I have a craving", systemImage: "lifebuoy")
            }
            .tint(coral)
        }
        .displayName("I have a craving")
        .description("Opens Big 12S on the craving page.")
    }
}

struct CravingLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CravingActivityAttributes.self) { context in
            HStack {
                Image(systemName: "lifebuoy").foregroundStyle(coral)
                VStack(alignment: .leading) {
                    Text("A craving · so far").font(.subheadline).foregroundStyle(coral)
                    Text(context.state.startedAt, style: .timer).font(.title2.monospacedDigit())
                }
                Spacer()
            }
            .padding()
            .widgetURL(SystemShared.cravingURL)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Image(systemName: "lifebuoy").foregroundStyle(coral) }
                DynamicIslandExpandedRegion(.center) { Text("A craving · so far").font(.subheadline) }
                DynamicIslandExpandedRegion(.trailing) { Text(context.state.startedAt, style: .timer).monospacedDigit().frame(width: 70) }
            } compactLeading: {
                Image(systemName: "lifebuoy").foregroundStyle(coral)
            } compactTrailing: {
                Text(context.state.startedAt, style: .timer).monospacedDigit().frame(width: 50).foregroundStyle(coral)
            } minimal: {
                Image(systemName: "lifebuoy").foregroundStyle(coral)
            }
            .widgetURL(SystemShared.cravingURL)
        }
    }
}
