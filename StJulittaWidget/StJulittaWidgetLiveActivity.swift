//
//  StJulittaWidgetLiveActivity.swift
//  StJulittaWidget
//
//  Created by John Hanna on 5/14/26.
//

import ActivityKit
import WidgetKit
import SwiftUI

struct StJulittaWidgetAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        // Dynamic stateful properties about your activity go here!
        var emoji: String
    }

    // Fixed non-changing properties about your activity go here!
    var name: String
}

struct StJulittaWidgetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: StJulittaWidgetAttributes.self) { context in
            // Lock screen/banner UI goes here
            VStack {
                Text("Hello \(context.state.emoji)")
            }
            .activityBackgroundTint(Color.cyan)
            .activitySystemActionForegroundColor(Color.black)

        } dynamicIsland: { context in
            DynamicIsland {
                // Expanded UI goes here.  Compose the expanded UI through
                // various regions, like leading/trailing/center/bottom
                DynamicIslandExpandedRegion(.leading) {
                    Text("Leading")
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("Trailing")
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("Bottom \(context.state.emoji)")
                    // more content
                }
            } compactLeading: {
                Text("L")
            } compactTrailing: {
                Text("T \(context.state.emoji)")
            } minimal: {
                Text(context.state.emoji)
            }
            .widgetURL(URL(string: "http://www.apple.com"))
            .keylineTint(Color.red)
        }
    }
}

extension StJulittaWidgetAttributes {
    fileprivate static var preview: StJulittaWidgetAttributes {
        StJulittaWidgetAttributes(name: "World")
    }
}

extension StJulittaWidgetAttributes.ContentState {
    fileprivate static var smiley: StJulittaWidgetAttributes.ContentState {
        StJulittaWidgetAttributes.ContentState(emoji: "😀")
     }
     
     fileprivate static var starEyes: StJulittaWidgetAttributes.ContentState {
         StJulittaWidgetAttributes.ContentState(emoji: "🤩")
     }
}

#Preview("Notification", as: .content, using: StJulittaWidgetAttributes.preview) {
   StJulittaWidgetLiveActivity()
} contentStates: {
    StJulittaWidgetAttributes.ContentState.smiley
    StJulittaWidgetAttributes.ContentState.starEyes
}
