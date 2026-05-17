import SwiftUI
import UIKit

// MARK: - Data Model

private struct GuideSubItem {
    let text: String
    let nested: String?
    init(_ text: String, nested: String? = nil) {
        self.text = text
        self.nested = nested
    }
}

private struct GuideQuestion {
    let number: Int
    let text: String
    let subItems: [GuideSubItem]
    init(_ number: Int, _ text: String, _ subItems: [GuideSubItem] = []) {
        self.number = number
        self.text = text
        self.subItems = subItems
    }
}

private struct GuideSection {
    let title: String
    let systemIcon: String
    let color: Color
    let questions: [GuideQuestion]
}

// MARK: - Content

private let guideSections: [GuideSection] = [
    GuideSection(title: "Prayer", systemIcon: "hands.and.sparkles.fill", color: .indigo, questions: [
        GuideQuestion(1, "Do you neglect your prayer or are you regular in prayers?", [
            GuideSubItem("Do you neglect them sometimes or completely?"),
            GuideSubItem("Have you thought of a solution for it?"),
            GuideSubItem("What was the result?")
        ]),
        GuideQuestion(2, "When do you pray?", [
            GuideSubItem("When you wake up in the morning?"),
            GuideSubItem("Before you sleep?"),
            GuideSubItem("Before and after eating?"),
            GuideSubItem("Before leaving home?"),
            GuideSubItem("Before you start any work?"),
            GuideSubItem("In any trouble you face?"),
            GuideSubItem("Do you pray while you are on the road?"),
            GuideSubItem("While you are with people?")
        ]),
        GuideQuestion(3, "Do you have long private prayers where you have a private conversation with God?", [
            GuideSubItem("Are you regular in these prayers?"),
            GuideSubItem("Are these prayers growing or diminishing?")
        ]),
        GuideQuestion(4, "Do you pray with the psalms?", [
            GuideSubItem("Do you pray all the prayers of the Agpeya or some of them?"),
            GuideSubItem("Which ones do you pray?"),
            GuideSubItem("If you do not pray with the psalms, why is that?")
        ]),
        GuideQuestion(5, "Do you memorize the psalms and litanies from the Agpeya?", [
            GuideSubItem("Is this memorization growing or diminishing?")
        ]),
        GuideQuestion(6, "Do you pray with a fervent heart?", [
            GuideSubItem("Do you pray with tears at times?"),
            GuideSubItem("Do you feel the presence of God while praying?"),
            GuideSubItem("Are your prayers lukewarm or sometimes hot and sometimes lukewarm?", nested: "Why?")
        ]),
        GuideQuestion(7, "Does your mind wander during prayers?", [
            GuideSubItem("During which kind of prayer does your mind wander?"),
            GuideSubItem("In which kind of topics does your mind wander?"),
            GuideSubItem("What is the length of time for which this occurs?"),
            GuideSubItem("What have you done to remedy this problem?")
        ]),
        GuideQuestion(8, "What is the posture of your body during prayer?", [
            GuideSubItem("Do you stand and lift up your hands to God?"),
            GuideSubItem("Do you kneel?"),
            GuideSubItem("Do you bow?"),
            GuideSubItem("Do you have any other posture?"),
            GuideSubItem("Do you stand respectfully in front of God?"),
            GuideSubItem("Do you bend your feet or lean your body against a wall?"),
            GuideSubItem("Do you move your hands or do your eyes look at other things?")
        ]),
        GuideQuestion(9, "Are there any special topics that occupy your mind during prayers?", [
            GuideSubItem("Do you pray for your sins and your spiritual life?"),
            GuideSubItem("Do you pray for others?"),
            GuideSubItem("Do you pray for those who bother you?"),
            GuideSubItem("Do you have material requests?")
        ]),
        GuideQuestion(10, "Do you give God your best time while you are fully active?", [
            GuideSubItem("Do you pray while you are physically and mentally exhausted?")
        ])
    ]),

    GuideSection(title: "Fasting", systemIcon: "moon.stars.fill", color: .purple, questions: [
        GuideQuestion(1, "Do you fast all the fasting days of the church or just some of them?", [
            GuideSubItem("Which fasting days do you practice regularly?"),
            GuideSubItem("Do you fast Wednesdays and Fridays of every week?"),
            GuideSubItem("Are there any obstacles which hinder your fasting?", nested: "What are they?")
        ]),
        GuideQuestion(2, "Do you abstain from food during fasting?", [
            GuideSubItem("For how long?")
        ]),
        GuideQuestion(3, "Do you desire a special kind of food?", [
            GuideSubItem("Do you fulfill that desire?"),
            GuideSubItem("Do you ask that special kinds of food be prepared for you?")
        ]),
        GuideQuestion(4, "Do you spend much on food in general and on its luxuries?"),
        GuideQuestion(5, "Do you eat between meals?")
    ]),

    GuideSection(title: "Giving Alms", systemIcon: "heart.fill", color: .pink, questions: [
        GuideQuestion(1, "Are you faithful in giving your tithes to God?"),
        GuideQuestion(2, "Do you only give your tithes or do you give generously?"),
        GuideQuestion(3, "What do you feel when you give?", [
            GuideSubItem("Do you feel pride or love towards Jesus's brothers?")
        ]),
        GuideQuestion(4, "Do you get annoyed sometimes by those who ask you for alms? Or do you give cheerfully?")
    ]),

    GuideSection(title: "Communion and Confession", systemIcon: "cross.circle.fill", color: .blue, questions: [
        GuideQuestion(1, "Are you regular and receiving communion?", [
            GuideSubItem("When was the last time you received communion?")
        ]),
        GuideQuestion(2, "Are you regular confession?", [
            GuideSubItem("When was the last time you confessed?")
        ]),
        GuideQuestion(3, "If you are negligent, what is the reason?"),
        GuideQuestion(4, "Do you feel there is something you want to hide from your priest?"),
        GuideQuestion(5, "Do you prepare an examine yourself thoroughly before confession?"),
        GuideQuestion(6, "Are there repeated sins in your confessions?", [
            GuideSubItem("What have you done to overcome them?")
        ])
    ])
]

// MARK: - Main View

struct ConfessionGuideView: View {
    @AppStorage("appFontSize") private var fontSize: Double = 16

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                introCard
                ForEach(0..<guideSections.count, id: \.self) { i in
                    GuideSectionCard(section: guideSections[i], fontSize: fontSize)
                }
            }
            .padding(16)
        }
        .scrollIndicators(.hidden)
        .background(Color(UIColor.systemGroupedBackground))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Confession Guide")
                    .font(.system(size: fontSize, weight: .semibold))
            }
        }
    }

    private var introCard: some View {
        ZStack(alignment: .topTrailing) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "heart.text.square.fill")
                    .font(.system(size: fontSize + 10))
                    .foregroundColor(.indigo)
                    .padding(.top, 2)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Prepare Your Heart")
                        .font(.system(size: fontSize + 1, weight: .bold))
                        .foregroundColor(.primary)
                    Text("Use these questions to examine yourself thoroughly before approaching confession.")
                        .font(.system(size: fontSize - 1))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .lineSpacing(4)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(UIColor.secondarySystemGroupedBackground))
            .cornerRadius(16)
            .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 3)
        }
    }
}

// MARK: - Section Card

private struct GuideSectionCard: View {
    let section: GuideSection
    let fontSize: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Colored header
            HStack(spacing: 10) {
                Image(systemName: section.systemIcon)
                    .font(.system(size: fontSize + 2))
                    .foregroundColor(.white)
                Text(section.title)
                    .font(.system(size: fontSize + 3, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Text("\(section.questions.count) questions")
                    .font(.system(size: fontSize - 3, weight: .medium))
                    .foregroundColor(.white.opacity(0.75))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(section.color)

            // Questions
            VStack(alignment: .leading, spacing: 0) {
                ForEach(0..<section.questions.count, id: \.self) { i in
                    GuideQuestionRow(
                        question: section.questions[i],
                        accentColor: section.color,
                        fontSize: fontSize,
                        isLast: i == section.questions.count - 1
                    )
                }
            }
            .background(Color(UIColor.secondarySystemGroupedBackground))
        }
        .cornerRadius(16)
        .shadow(color: Color.black.opacity(0.07), radius: 8, x: 0, y: 3)
    }
}

// MARK: - Question Row

private struct GuideQuestionRow: View {
    let question: GuideQuestion
    let accentColor: Color
    let fontSize: Double
    let isLast: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                // Number badge
                ZStack {
                    Circle()
                        .fill(accentColor.opacity(0.12))
                        .frame(width: 30, height: 30)
                    Text("\(question.number)")
                        .font(.system(size: fontSize - 3, weight: .bold))
                        .foregroundColor(accentColor)
                }
                .padding(.top, 1)

                VStack(alignment: .leading, spacing: 10) {
                    Text(question.text)
                        .font(.system(size: fontSize, weight: .medium))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .lineSpacing(3)

                    if !question.subItems.isEmpty {
                        subItemsBlock
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)

            if !isLast {
                Divider()
                    .padding(.leading, 58)
            }
        }
    }

    private var subItemsBlock: some View {
        HStack(alignment: .top, spacing: 10) {
            // Left accent bar
            RoundedRectangle(cornerRadius: 2)
                .fill(accentColor.opacity(0.35))
                .frame(width: 2)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(0..<question.subItems.count, id: \.self) { i in
                    let item = question.subItems[i]
                    VStack(alignment: .leading, spacing: 5) {
                        Text(item.text)
                            .font(.system(size: fontSize - 1))
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .lineSpacing(3)

                        if let nested = item.nested {
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "arrow.turn.down.right")
                                    .font(.system(size: fontSize - 4))
                                    .foregroundColor(Color(UIColor.tertiaryLabel))
                                    .padding(.top, 2)
                                Text(nested)
                                    .font(.system(size: fontSize - 2))
                                    .foregroundColor(Color(UIColor.tertiaryLabel))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.leading, 4)
                        }
                    }
                }
            }
        }
        .padding(12)
        .background(Color(UIColor.systemGroupedBackground))
        .cornerRadius(10)
    }
}

#Preview {
    NavigationStack {
        ConfessionGuideView()
    }
}
