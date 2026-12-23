import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: LibraryStore
    @AppStorage("ageConfirmed") private var ageConfirmed = false
    @AppStorage("appLockEnabled") private var appLockEnabled = false
    @State private var locked = false

    var body: some View {
        Group {
            if !ageConfirmed {
                AgeGateView { ageConfirmed = true }
            } else if locked {
                LockView { locked = false }
            } else {
                TabView {
                    HomeView()
                        .tabItem { Label("首页", systemImage: "house") }
                    LibraryView()
                        .tabItem { Label("书架", systemImage: "books.vertical") }
                    SettingsView()
                        .tabItem { Label("设置", systemImage: "gearshape") }
                }
            }
        }
        .onAppear {
            if appLockEnabled { locked = true }
        }
    }
}

struct AgeGateView: View {
    var onConfirm: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Text("18+")
                .font(.system(size: 56, weight: .bold))
                .foregroundColor(.red)
            Text("本应用为空壳框架，不内置任何内容。\n导入的源可能包含成人内容，仅限年满 18 周岁用户使用。")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal)
            Button("我已年满 18 周岁，进入") { onConfirm() }
                .buttonStyle(.borderedProminent)
            Spacer()
        }
        .padding()
    }
}

/// 应用锁占位：当前为按钮解锁，后续接 LocalAuthentication（Face ID / 密码）。
struct LockView: View {
    var onUnlock: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "lock.fill")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            Text("已锁定").font(.headline)
            Button("解锁") { onUnlock() }
                .buttonStyle(.borderedProminent)
            Spacer()
        }
        .padding()
    }
}
