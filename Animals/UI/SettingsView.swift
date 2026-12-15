import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: PlaybackSettings
    @Environment(\.dismiss) private var dismiss
    let animals: [Animal]
    let credits: [Credit]
    @State private var showingCredits = false

    var body: some View {
        NavigationView {
            List {
                Section {
                    ForEach($settings.steps) { $setting in
                        StepRow(setting: $setting) { settings.setShown(setting.step, $0) }
                    }
                    .onMove(perform: settings.move)
                } header: {
                    Text("點動物時播放")
                } footer: {
                    Text("眼睛：要不要放在主畫面上，隱藏的不會播放。開關：點動物時要不要播放。拖曳右側把手調整順序，由上往下播放。")
                }

                Section {
                    Toggle(isOn: $settings.opensCard) {
                        Label("點動物時放大顯示", systemImage: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                    }
                    .frame(minHeight: 52)
                    .accessibilityIdentifier("opens-card")
                } footer: {
                    Text("關閉後點動物只播放聲音，不打開照片卡。")
                }

                // A Button, not a NavigationLink row: the list is held in edit mode for
                // the drag handles, and rows of an editing list don't navigate.
                Section {
                    Button {
                        showingCredits = true
                    } label: {
                        HStack {
                            Text("照片與聲音來源").foregroundColor(.primary)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(.secondary)
                        }
                    }
                    .accessibilityIdentifier("credits")
                } footer: {
                    Text("照片來自 Wikimedia Commons；叫聲來自 Wikimedia Commons、Freesound、archive.org 等。作者與授權逐一列在上面。")
                }
            }
            .listStyle(.insetGrouped)
            .background(
                NavigationLink(isActive: $showingCredits) {
                    CreditsView(animals: animals, credits: credits)
                } label: {
                    EmptyView()
                }
                .hidden()
            )
            // Always in edit mode so the drag handles show without an extra Edit tap.
            .environment(\.editMode, .constant(.active))
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}

/// One step: whether its switch is on the home screen (the eye), and whether it plays
/// (the toggle, dimmed while hidden because a hidden step never plays).
private struct StepRow: View {
    @Binding var setting: StepSetting
    let setShown: (Bool) -> Void

    var body: some View {
        HStack(spacing: 12) {
            IconImage(fileName: setting.step.iconFileName).frame(width: 30, height: 30)
            Text(setting.step.label)
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .foregroundColor(setting.shown ? .primary : .secondary)
            Spacer()
            // Borderless: in an editing list a plain button makes the whole row its target.
            Button {
                setShown(!setting.shown)
            } label: {
                Image(systemName: setting.shown ? "eye.fill" : "eye.slash")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(setting.shown ? .accentColor : .secondary)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("在主畫面顯示 \(setting.step.label)")
            .accessibilityValue(setting.shown ? "開" : "關")
            .accessibilityIdentifier("show-\(setting.step.rawValue)")
            Toggle("", isOn: $setting.enabled)
                .labelsHidden()
                .disabled(!setting.shown)
                .accessibilityLabel("播放 \(setting.step.label)")
                .accessibilityIdentifier("step-\(setting.step.rawValue)")
        }
        .frame(minHeight: 52)
    }
}
