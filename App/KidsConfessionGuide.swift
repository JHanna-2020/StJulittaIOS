import SwiftUI
import UIKit

// MARK: - Data Model

private struct KidsSubItem {
    let text: String
    init(_ text: String) { self.text = text }
}

private struct KidsQuestion {
    let number: Int
    let text: String
    let subItems: [KidsSubItem]
    init(_ number: Int, _ text: String, _ subItems: [KidsSubItem] = []) {
        self.number = number
        self.text = text
        self.subItems = subItems
    }
}

private struct KidsSection {
    let title: String
    let systemIcon: String
    let color: Color
    let questions: [KidsQuestion]
}

// MARK: - Content

private let kidsSections: [KidsSection] = [

    KidsSection(title: "Prayer", systemIcon: "sparkles", color: Color(red: 0.95, green: 0.65, blue: 0.10), questions: [
        KidsQuestion(1, "Do you say your prayers every morning and every night?"),
        KidsQuestion(2, "Do you pray before and after meals?"),
        KidsQuestion(3, "When you pray, do you think about God or does your mind wander to other things?"),
        KidsQuestion(4, "Do you talk to God like He is your best friend?"),
        KidsQuestion(5, "Do you thank God for the good things in your life?"),
        KidsQuestion(6, "Do you ask God to help you when you are scared, sad, or in trouble?")
    ]),

    KidsSection(title: "Fasting", systemIcon: "moon.fill", color: .purple, questions: [
        KidsQuestion(1, "Do you try to fast on the fasting days with your family?"),
        KidsQuestion(2, "Do you complain about fasting, or do you try your best?"),
        KidsQuestion(3, "Have you ever eaten food secretly when you were supposed to be fasting?")
    ]),

    KidsSection(title: "Going to Church", systemIcon: "building.columns.fill", color: .blue, questions: [
        KidsQuestion(1, "Do you go to church every Sunday?"),
        KidsQuestion(2, "Do you pay attention during the Liturgy, or do you get distracted?"),
        KidsQuestion(3, "Do you come to church on time?"),
        KidsQuestion(4, "Do you behave well and quietly in church?"),
        KidsQuestion(5, "Do you serve at church or help in any way, like Sunday School?")
    ]),

    KidsSection(title: "How I Treat Others", systemIcon: "figure.2.arms.open", color: .green, questions: [
        KidsQuestion(1, "Are you kind to everyone — your family, friends, and classmates?"),
        KidsQuestion(2, "Have you said something mean or hurtful to someone?", [
            KidsSubItem("Did you say sorry to them?")
        ]),
        KidsQuestion(3, "Have you been in a fight or argument with someone?", [
            KidsSubItem("Did you make peace with them after?")
        ]),
        KidsQuestion(4, "Do you share with others?"),
        KidsQuestion(5, "Do you obey your parents and teachers?"),
        KidsQuestion(6, "Have you ever made fun of someone or left someone out on purpose?"),
        KidsQuestion(7, "Do you help people when they need it?"),
        KidsQuestion(8, "Have you ever taken something that was not yours?", [
            KidsSubItem("Did you give it back or make it right?")
        ])
    ]),

    KidsSection(title: "What I Say", systemIcon: "bubble.left.fill", color: .pink, questions: [
        KidsQuestion(1, "Do you always tell the truth, or do you lie sometimes?"),
        KidsQuestion(2, "Have you ever said bad or rude words?"),
        KidsQuestion(3, "Have you ever talked back to your parents or teachers in a disrespectful way?"),
        KidsQuestion(4, "Do you say kind things about others, or do you talk badly about them?"),
        KidsQuestion(5, "Have you ever said something to make another person feel bad about themselves?")
    ]),

    KidsSection(title: "My Thoughts", systemIcon: "cloud.fill", color: .indigo, questions: [
        KidsQuestion(1, "Do you ever have thoughts that you know are not good?", [
            KidsSubItem("Do you try to push those thoughts away and pray?")
        ]),
        KidsQuestion(2, "Do you ever think mean or unkind things about others?"),
        KidsQuestion(3, "Do you watch, read, or look at things on a screen that you know you should not?")
    ]),

    KidsSection(title: "My Heart", systemIcon: "heart.fill", color: .red, questions: [
        KidsQuestion(1, "Are you jealous of things that other kids have?"),
        KidsQuestion(2, "Do you get angry easily?", [
            KidsSubItem("When you get angry, do you calm down quickly or do you stay upset for a long time?")
        ]),
        KidsQuestion(3, "Are you thankful for everything God has given you?"),
        KidsQuestion(4, "When you do something wrong, do you feel sorry in your heart?"),
        KidsQuestion(5, "Is there anything you feel shy or scared to tell your priest?")
    ])
]

// MARK: - Main View

struct KidsConfessionGuideView: View {
    @AppStorage("appFontSize") private var fontSize: Double = 16
    @State private var expandedSections: Set<Int> = []

    private var allExpanded: Bool { expandedSections.count == kidsSections.count }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 16) {
                    introCard
                    sectionIndexBar(proxy: proxy)
                    ForEach(0..<kidsSections.count, id: \.self) { i in
                        KidsSectionCard(
                            section: kidsSections[i],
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
                Text("Kids Confession Guide")
                    .font(.system(size: fontSize, weight: .semibold))
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(allExpanded ? "Collapse All" : "Expand All") {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                        if allExpanded {
                            expandedSections.removeAll()
                        } else {
                            expandedSections = Set(0..<kidsSections.count)
                        }
                    }
                }
                .font(.system(size: fontSize - 3, weight: .medium))
            }
        }
    }

    private var introCard: some View {
        VStack(spacing: 12) {
            HStack(spacing: 0) {
                ForEach(["star.fill", "cross.fill", "star.fill"], id: \.self) { icon in
                    Image(systemName: icon)
                        .font(.system(size: fontSize - 2))
                        .foregroundColor(Color(red: 0.95, green: 0.65, blue: 0.10))
                        .frame(maxWidth: .infinity)
                }
            }
            Text("Before You Go to Confession")
                .font(.system(size: fontSize + 3, weight: .bold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)
            Text("These questions will help you think about your life and remember things to talk to your priest about. God loves you very much and is so happy when you want to be closer to Him!")
                .font(.system(size: fontSize - 1))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .lineSpacing(4)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .cornerRadius(20)
        .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 3)
    }

    private func sectionIndexBar(proxy: ScrollViewProxy) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(0..<kidsSections.count, id: \.self) { i in
                    let section = kidsSections[i]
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
                                .font(.system(size: fontSize - 4, weight: .semibold))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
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

private struct KidsSectionCard: View {
    let section: KidsSection
    let fontSize: Double
    @Binding var isExpanded: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                isExpanded.toggle()
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(.white.opacity(0.25))
                            .frame(width: 40, height: 40)
                        Image(systemName: section.systemIcon)
                            .font(.system(size: fontSize + 2))
                            .foregroundColor(.white)
                    }
                    Text(section.title)
                        .font(.system(size: fontSize + 2, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                    Text("\(section.questions.count) Q")
                        .font(.system(size: fontSize - 3, weight: .semibold))
                        .foregroundColor(.white.opacity(0.8))
                    Image(systemName: "chevron.down")
                        .font(.system(size: fontSize - 2, weight: .bold))
                        .foregroundColor(.white.opacity(0.9))
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: isExpanded)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
            }
            .buttonStyle(.plain)
            .background(section.color)

            if isExpanded {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(0..<section.questions.count, id: \.self) { i in
                        KidsQuestionRow(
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
        .cornerRadius(20)
        .shadow(color: Color.black.opacity(0.07), radius: 8, x: 0, y: 3)
        .clipped()
    }
}

// MARK: - Question Row

private struct KidsQuestionRow: View {
    let question: KidsQuestion
    let accentColor: Color
    let fontSize: Double
    let isLast: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    Circle()
                        .fill(accentColor.opacity(0.15))
                        .frame(width: 34, height: 34)
                    Text("\(question.number)")
                        .font(.system(size: fontSize - 2, weight: .bold))
                        .foregroundColor(accentColor)
                }
                .padding(.top, 1)

                VStack(alignment: .leading, spacing: 10) {
                    Text(question.text)
                        .font(.system(size: fontSize, weight: .medium))
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .lineSpacing(4)

                    if !question.subItems.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(0..<question.subItems.count, id: \.self) { j in
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: "arrow.turn.down.right")
                                        .font(.system(size: fontSize - 4))
                                        .foregroundColor(accentColor.opacity(0.7))
                                        .padding(.top, 3)
                                    Text(question.subItems[j].text)
                                        .font(.system(size: fontSize - 1))
                                        .foregroundColor(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .lineSpacing(3)
                                }
                            }
                        }
                        .padding(12)
                        .background(accentColor.opacity(0.07))
                        .cornerRadius(12)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)

            if !isLast {
                Divider()
                    .padding(.leading, 64)
            }
        }
    }
}

#Preview {
    NavigationStack {
        KidsConfessionGuideView()
    }
}
