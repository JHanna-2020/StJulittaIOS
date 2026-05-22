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

    // MARK: Prayer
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

    // MARK: Fasting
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

    // MARK: Giving Alms
    GuideSection(title: "Giving Alms", systemIcon: "heart.fill", color: .pink, questions: [
        GuideQuestion(1, "Are you faithful in giving your tithes to God?"),
        GuideQuestion(2, "Do you only give your tithes or do you give generously?"),
        GuideQuestion(3, "What do you feel when you give?", [
            GuideSubItem("Do you feel pride or love towards Jesus's brothers?")
        ]),
        GuideQuestion(4, "Do you get annoyed sometimes by those who ask you for alms? Or do you give cheerfully?")
    ]),

    // MARK: Communion and Confession
    GuideSection(title: "Communion and Confession", systemIcon: "cross.circle.fill", color: .blue, questions: [
        GuideQuestion(1, "Are you regular and receiving communion?", [
            GuideSubItem("When was the last time you received communion?")
        ]),
        GuideQuestion(2, "Are you regular in confession?", [
            GuideSubItem("When was the last time you confessed?")
        ]),
        GuideQuestion(3, "If you are negligent, what is the reason?"),
        GuideQuestion(4, "Do you feel there is something you want to hide from your priest?"),
        GuideQuestion(5, "Do you prepare and examine yourself thoroughly before confession?"),
        GuideQuestion(6, "Are there repeated sins in your confessions?", [
            GuideSubItem("What have you done to overcome them?")
        ])
    ]),

    // MARK: Reading
    GuideSection(title: "Reading", systemIcon: "book.fill", color: .teal, questions: [
        GuideQuestion(1, "Do you read the bible regularly?", [
            GuideSubItem("Do you read in sequence?")
        ]),
        GuideQuestion(2, "Do you meditate in your readings?", [
            GuideSubItem("Do you write these meditations or just think about them?")
        ]),
        GuideQuestion(3, "Do you study the bible?", [
            GuideSubItem("Do you read any commentaries?")
        ]),
        GuideQuestion(4, "Do you read other religious books?", [
            GuideSubItem("What kind? (spiritual lives of saints, dogma, etc…)?"),
            GuideSubItem("Do you read regularly?")
        ]),
        GuideQuestion(5, "Do you read inappropriate books or magazines?", [
            GuideSubItem("Do you sometimes read topics that make you stumble?")
        ]),
        GuideQuestion(6, "What is the average time you devote to spiritual readings every day or every week?"),
        GuideQuestion(7, "Do you try to apply what you read in your life?", [
            GuideSubItem("Do you train yourself spiritual exercise?")
        ])
    ]),

    // MARK: Metanias
    GuideSection(title: "Metanias", systemIcon: "arrow.down.circle.fill", color: .orange, questions: [
        GuideQuestion(1, "Do you do metanias, that is, bowing before God while asking for forgiveness?", [
            GuideSubItem("How many do you do?"),
            GuideSubItem("Are they accompanied by short prayers?")
        ])
    ]),

    // MARK: Going to Church
    GuideSection(title: "Going to Church", systemIcon: "building.columns.fill", color: .green, questions: [
        GuideQuestion(1, "Do you go to church and attend the Divine Liturgy regularly?", [
            GuideSubItem("If there are obstacles in your way, what are they?")
        ]),
        GuideQuestion(2, "Do you attend the Divine Liturgy while fasting?"),
        GuideQuestion(3, "Do you come early to the Divine Liturgy?", [
            GuideSubItem("Do you attend all of the prayers?")
        ]),
        GuideQuestion(4, "Do you attend other meetings other than the Divine Liturgy, such as the vesper services, sermons, youth meeting, Sunday school, etc…?", [
            GuideSubItem("Do you attend them regularly?")
        ]),
        GuideQuestion(5, "Do you serve in the church?", [
            GuideSubItem("Are you faithful in your service?"),
            GuideSubItem("Are there any problems that bother you?")
        ])
    ]),

    // MARK: Spiritual Exercise
    GuideSection(title: "Spiritual Exercise", systemIcon: "flame.fill", color: Color(red: 0.15, green: 0.60, blue: 0.50), questions: [
        GuideQuestion(1, "Do you have spiritual exercises?", [
            GuideSubItem("What are they?"),
            GuideSubItem("Are you successful in applying them?"),
            GuideSubItem("If not, what are the reasons for your failure?")
        ]),
        GuideQuestion(2, "Are there any virtues, which you would like to attain?")
    ]),

    // MARK: Your relationship with people
    GuideSection(title: "Your relationship with people", systemIcon: "person.2.fill", color: .brown, questions: [
        GuideQuestion(1, "Do you have good relations with people?", [
            GuideSubItem("Old"),
            GuideSubItem("Young"),
            GuideSubItem("Family members"),
            GuideSubItem("Colleagues"),
            GuideSubItem("Others"),
            GuideSubItem("If not, why?")
        ]),
        GuideQuestion(2, "Have you been angry with someone?", [
            GuideSubItem("For what reasons?")
        ]),
        GuideQuestion(3, "Was your anger suppressed or apparent?", [
            GuideSubItem("Did you raise your voice?"),
            GuideSubItem("Did you say any words that hurt others?"),
            GuideSubItem("Did you insult them or fight with them?")
        ]),
        GuideQuestion(4, "Did you anger go away fast or did it remain for a long time?", [
            GuideSubItem("For how long?"),
            GuideSubItem("Did you have bad thoughts because of your anger?"),
            GuideSubItem("Did your anger leave bad feelings towards any person?"),
            GuideSubItem("Did this anger change to hatred for a period?"),
            GuideSubItem("Did this anger remain in your heart as enmity with someone?")
        ]),
        GuideQuestion(5, "If you were angry with someone, have you reconciled with him/her?", [
            GuideSubItem("Did you initiate this reconciliation or did other interfere?"),
            GuideSubItem("How long did this enmity last?"),
            GuideSubItem("Is everything alright now?")
        ]),
        GuideQuestion(6, "Is there anyone who offends or makes you angry?", [
            GuideSubItem("What is your relation towards him or her outwardly and inwardly?")
        ]),
        GuideQuestion(7, "To what extent do you have virtues such as perseverance, long suffering, forgiving, and loving your enemies?"),
        GuideQuestion(8, "Do you sometimes hurt others even by joking through ignorance or by being forgetful?", [
            GuideSubItem("What have you done to overcome this matter?"),
            GuideSubItem("Have you apologized to those whom you hurt?")
        ]),
        GuideQuestion(9, "Do you hurt others with the excuse of defending the truth?", [
            GuideSubItem("How did you hurt them?")
        ]),
        GuideQuestion(10, "What are the obstacles towards the virtue of meekness in your behavior?"),
        GuideQuestion(11, "Do you have to abuse the rights of anyone?", [
            GuideSubItem("Do you perform all your duties towards everyone faithfully whether in the family, at work, in church, or your social relations?")
        ]),
        GuideQuestion(12, "Do you keep bad company?", [
            GuideSubItem("With whom?"),
            GuideSubItem("What sins do you commit because of this bad company?"),
            GuideSubItem("Do you have friends who drive you away from the church and from God's love?")
        ]),
        GuideQuestion(13, "Are your financial relations with people good?", [
            GuideSubItem("Were you unjust with anyone?"),
            GuideSubItem("Did you cheat anyone?")
        ]),
        GuideQuestion(14, "Do you perform your financial obligations toward God; the virtue of giving alms?", [
            GuideSubItem("What is your relation towards tithes, the first fruits and participating in the needs of the church?")
        ]),
        GuideQuestion(15, "Are you humble and treating other people or do you treat anyone with pride?"),
        GuideQuestion(16, "Do you behave violently towards others or treat them unkindly?", [
            GuideSubItem("On the other hand, are you calm, merciful, and moderate?"),
            GuideSubItem("Are you passive?"),
            GuideSubItem("What kinds of sins do you commit due to your passive nature?")
        ]),
        GuideQuestion(17, "Do you love to have people praise you?", [
            GuideSubItem("Do you seek that? How?"),
            GuideSubItem("What is your feeling if someone rebukes you, ignores you, rejects you, or does not treat you appropriately?")
        ]),
        GuideQuestion(18, "Do you try sometimes to pretend before people to be the opposite of what you are?"),
        GuideQuestion(19, "Is your behavior an obstacle to others?"),
        GuideQuestion(20, "Do you serve others and tire yourself for others comfort?")
    ]),

    // MARK: Sins of the Tongue
    GuideSection(title: "Sins of the Tongue", systemIcon: "bubble.left.fill", color: .red, questions: [
        GuideQuestion(1, "What are the sins that you commit with your tongue?", [
            GuideSubItem("Do you lie, judge others, blasphemy, swear, insult, humiliate someone, bad humor, silly discussions, or any inappropriate talk, etc…?")
        ]),
        GuideQuestion(2, "With whom have you sinned?", [
            GuideSubItem("And to whom?"),
            GuideSubItem("How many times (if possible) and for what reason?"),
            GuideSubItem("Did this matter become a habit?")
        ]),
        GuideQuestion(3, "Have you thought of overcoming those sins? How?", [
            GuideSubItem("What was the result?")
        ]),
        GuideQuestion(4, "Are you very talkative?", [
            GuideSubItem("Do you talk about subjects that you do not understand?"),
            GuideSubItem("Do you feel that you waste your time in useless talking instead of talking about something more useful?")
        ]),
        GuideQuestion(5, "Do you sing worldly songs?", [
            GuideSubItem("Do you sometimes use words that are inappropriate for God's children to use?")
        ]),
        GuideQuestion(6, "Is your voice loud or harsh?", [
            GuideSubItem("Do you think before you talk?"),
            GuideSubItem("Do you interrupt during discussions?"),
            GuideSubItem("Do you make mistakes while discussing something?")
        ]),
        GuideQuestion(7, "Do you interfere in other people's business?", [
            GuideSubItem("Do you give your opinion even if you are not asked?"),
            GuideSubItem("Do you like to be always critical of others, rebuke and advise others, even those who are older than you, those who are strangers or even those who do not accept your advice?")
        ]),
        GuideQuestion(8, "Have you trained yourself to be silent?", [
            GuideSubItem("What are the results?")
        ])
    ]),

    // MARK: Sins of the Thought
    GuideSection(title: "Sins of the Thought", systemIcon: "brain", color: Color(red: 0.30, green: 0.30, blue: 0.45), questions: [
        GuideQuestion(1, "What kinds of sins do you fall into by your thoughts?", [
            GuideSubItem("Is it adultery, lust, thoughts of wrath, hatred, revenge, judging others, thinking evil, pride, envy, blasphemy, doubt or daydreaming?")
        ]),
        GuideQuestion(2, "Does this thought stay with you for a long period?", [
            GuideSubItem("For how long?")
        ]),
        GuideQuestion(3, "Does a negative thought come to you from outside?", [
            GuideSubItem("Do you try to cast it away or do you welcome the thought, enjoy it, and try to build on it other thoughts?")
        ]),
        GuideQuestion(4, "Does the thought change into lust and tempt you to actually sin?", [
            GuideSubItem("Every time you sin by thought, do you also sin by deed?")
        ]),
        GuideQuestion(5, "Is your mind occupied with cares of this world, its many problems and worries?")
    ]),

    // MARK: Sins by Senses
    GuideSection(title: "Sins by Senses", systemIcon: "eye.fill", color: Color(red: 0.75, green: 0.25, blue: 0.00), questions: [
        GuideQuestion(1, "What are the sins that you fall into by your senses; By sight, hearing or touch?", [
            GuideSubItem("Do you fall into adultery by your senses?"),
            GuideSubItem("Do you desire what others have?"),
            GuideSubItem("Do you spy on others?"),
            GuideSubItem("Do you listen to dirty jokes and words?")
        ])
    ]),

    // MARK: Sins by the Heart
    GuideSection(title: "Sins by the Heart", systemIcon: "heart.slash.fill", color: Color(red: 0.65, green: 0.00, blue: 0.15), questions: [
        GuideQuestion(1, "Are there any desires and feelings in your heart that do not please God?", [
            GuideSubItem("In your heart, is there any envy, jealousy, hatred, a desire to be rich, desire for high positions, love of authority, pride, love of the world, vain glory, love of the flesh, or love of revenge?")
        ]),
        GuideQuestion(2, "In your heart is there any wrath, complaints, despair, or sadness?"),
        GuideQuestion(3, "Do these feelings and desires appear in your daily life, in your thoughts and your dreams?")
    ]),

    // MARK: Sins of Deeds
    GuideSection(title: "Sins of Deeds", systemIcon: "exclamationmark.triangle.fill", color: Color(red: 0.40, green: 0.00, blue: 0.00), questions: [
        GuideQuestion(1, "What are the actual sins you have committed?", [
            GuideSubItem("What commandments have you broken?", nested: "Adultery, stealing, killing, fighting, drinking, rebellion, negligence, bad habits, etc...?")
        ]),
        GuideQuestion(2, "How many times have you repeated sin?", [
            GuideSubItem("With whom have you sinned and to whom?")
        ]),
        GuideQuestion(3, "What are the bad consequences of your sin?", [
            GuideSubItem("Have you treated them or do they still exist?")
        ]),
        GuideQuestion(4, "Are there constant causes that lead you to sin?", [
            GuideSubItem("What are they?"),
            GuideSubItem("Are there occasional causes or have they become a habit?"),
            GuideSubItem("What have you done to avoid these causes?")
        ]),
        GuideQuestion(5, "Have you tried to repent and forsake these sins?", [
            GuideSubItem("Have you succeeded or failed in repenting?")
        ])
    ])
]

// MARK: - Main View

struct ConfessionGuideView: View {
    @AppStorage("appFontSize") private var fontSize: Double = 16
    @State private var expandedSections: Set<Int> = []

    private var allExpanded: Bool { expandedSections.count == guideSections.count }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 16) {
                    introCard
                    sectionIndexBar(proxy: proxy)
                    ForEach(0..<guideSections.count, id: \.self) { i in
                        GuideSectionCard(
                            section: guideSections[i],
                            fontSize: fontSize,
                            isExpanded: Binding(
                                get: { expandedSections.contains(i) },
                                set: { expanded in
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                        if expanded { expandedSections.insert(i) }
                                        else { expandedSections.remove(i) }
                                    }
                                }
                            )
                        )
                        .id(i)
                    }
                }
                .padding(16)
            }
            .scrollIndicators(.hidden)
            .background(Color(UIColor.systemGroupedBackground))
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text("Confession Guide")
                    .font(.system(size: fontSize, weight: .semibold))
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(allExpanded ? "Collapse All" : "Expand All") {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        if allExpanded {
                            expandedSections.removeAll()
                        } else {
                            expandedSections = Set(0..<guideSections.count)
                        }
                    }
                }
                .font(.system(size: fontSize - 3, weight: .medium))
            }
        }
    }

    private var introCard: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "note.text")
                .font(.system(size: fontSize + 8))
                .foregroundColor(.indigo)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 6) {
                Text("Note")
                    .font(.system(size: fontSize, weight: .bold))
                    .foregroundColor(.primary)
                Text("These questions are meant to help you examine yourself accurately so your confession may reveal what is inside you.")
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

    private func sectionIndexBar(proxy: ScrollViewProxy) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(0..<guideSections.count, id: \.self) { i in
                    let section = guideSections[i]
                    let isExpanded = expandedSections.contains(i)
                    Button {
                        _ = withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                            expandedSections.insert(i)
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                            withAnimation(.easeInOut(duration: 0.4)) {
                                proxy.scrollTo(i, anchor: .top)
                            }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: section.systemIcon)
                                .font(.system(size: fontSize - 4))
                            Text(section.title)
                                .font(.system(size: fontSize - 4, weight: .medium))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(isExpanded ? section.color : section.color.opacity(0.12))
                        .foregroundColor(isExpanded ? .white : section.color)
                        .cornerRadius(20)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 4)
        }
    }
}

// MARK: - Section Card

private struct GuideSectionCard: View {
    let section: GuideSection
    let fontSize: Double
    @Binding var isExpanded: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Tappable header
            Button {
                isExpanded.toggle()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: section.systemIcon)
                        .font(.system(size: fontSize + 2))
                        .foregroundColor(.white)
                        .frame(width: 28)
                    Text(section.title)
                        .font(.system(size: fontSize + 1, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Text("\(section.questions.count) Q")
                        .font(.system(size: fontSize - 3, weight: .medium))
                        .foregroundColor(.white.opacity(0.75))
                    Image(systemName: "chevron.down")
                        .font(.system(size: fontSize - 3, weight: .semibold))
                        .foregroundColor(.white.opacity(0.85))
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: isExpanded)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
            }
            .buttonStyle(.plain)
            .background(section.color)

            // Expandable questions
            if isExpanded {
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
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .cornerRadius(16)
        .shadow(color: Color.black.opacity(0.07), radius: 8, x: 0, y: 3)
        .clipped()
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
