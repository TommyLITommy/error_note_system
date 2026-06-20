import SwiftUI

/// 主导航 Tab，对应 Web 端 App.tsx 路由
enum MainTab: String, CaseIterable {
    case bank = "错题库"
    case review = "错题复习"
}

/**
 * 主内容视图：侧栏（Drawer）+ Tab 内容
 * 对应 Web 端 layouts/AppLayout.tsx + components/Sidebar.tsx
 */
struct ContentView: View {
    @StateObject private var appVM = AppViewModel()
    @State private var selectedTab: MainTab = .bank
    @State private var showSidebar = false

    var body: some View {
        NavigationSplitView {
            sidebarContent
                .navigationTitle("错题管理系统")
        } detail: {
            TabView(selection: $selectedTab) {
                WrongQuestionBankView(appVM: appVM, selectedTab: $selectedTab)
                    .tabItem { Label("错题库", systemImage: "externaldrive") }
                    .tag(MainTab.bank)

                ReviewSessionView(appVM: appVM)
                    .tabItem { Label("错题复习", systemImage: "book") }
                    .tag(MainTab.review)
            }
        }
        .alert("提示", isPresented: Binding(
            get: { appVM.toastMessage != nil },
            set: { if !$0 { appVM.toastMessage = nil } }
        )) {
            Button("确定") { appVM.toastMessage = nil }
        } message: {
            Text(appVM.toastMessage ?? "")
        }
    }

    /// 侧栏：用户切换、科目、题型筛选
    @ViewBuilder
    private var sidebarContent: some View {
        List {
            Section {
                UserSwitcherView(appVM: appVM)
            }

            Section("科目") {
                Picker("选择科目", selection: Binding(
                    get: { appVM.selectedSubject ?? 0 },
                    set: { appVM.onSubjectChange($0) }
                )) {
                    ForEach(appVM.subjects) { subject in
                        Text("\(subject.icon ?? "") \(subject.name)").tag(subject.id)
                    }
                }
            }

            Section("导航") {
                ForEach(MainTab.allCases, id: \.self) { tab in
                    Button {
                        selectedTab = tab
                    } label: {
                        Label(tab.rawValue, systemImage: tab == .bank ? "externaldrive" : "book")
                    }
                    .foregroundStyle(selectedTab == tab ? Color.accentColor : Color.primary)
                }
            }

            Section("题型筛选") {
                if appVM.typesLoading {
                    ProgressView()
                } else {
                    Button {
                        appVM.onQuestionTypeChange(0)
                    } label: {
                        HStack {
                            Text("全部题型")
                            Spacer()
                            if appVM.selectedQuestionType == nil || appVM.selectedQuestionType == 0 {
                                Image(systemName: "checkmark").foregroundStyle(.blue)
                            }
                        }
                    }

                    ForEach(appVM.questionTypes) { qt in
                        Button {
                            appVM.onQuestionTypeChange(qt.id)
                        } label: {
                            HStack {
                                Text(qt.name)
                                Spacer()
                                Text("\(qt.question_count ?? 0)")
                                    .font(.caption)
                                    .padding(.horizontal, 6)
                                    .background(Color.blue.opacity(0.15))
                                    .clipShape(Capsule())
                                if appVM.selectedQuestionType == qt.id {
                                    Image(systemName: "checkmark").foregroundStyle(.blue)
                                }
                            }
                        }
                    }
                }
            }
        }
        .task(id: appVM.typeCountVersion) {
            if let sid = appVM.selectedSubject {
                await appVM.loadQuestionTypes(subjectId: sid)
            }
        }
    }
}
