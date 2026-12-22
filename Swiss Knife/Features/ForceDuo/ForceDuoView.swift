//
//  ForceDuoView.swift
//  Swiss Knife — Force Duo integration
//
//  SwiftUI front-end for FDEngine, in Swiss Knife's plain-List style. Pushed from
//  TweaksView inside the existing navigation stack (no NavigationView of its own).
//  Ported and adapted from ForceDuoApp (github.com/34306/ForceDuoApp) by 34306.
//

import SwiftUI
import UIKit

struct ForceDuoView: View {
    @ObservedObject var mgr: SwissKnifeManager
    @StateObject private var catalog = FDAppCatalog()

    @State private var search = ""
    @State private var filter: FDAppFilter = .legacy
    @State private var confirmApply = false
    @State private var confirmStuck = false
    @State private var showLog = false

    var body: some View {
        let items = catalog.apps(for: filter, search: search)
        List {
            FDHeaderSection(catalog: catalog)

            Section {
                Picker(L("Фильтр"), selection: $filter) {
                    ForEach(FDAppFilter.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 12, bottom: 4, trailing: 12))
            }

            if catalog.loading && catalog.apps.isEmpty {
                Section {
                    HStack { Spacer(); ProgressView(L("Читаю список приложений…")); Spacer() }
                        .listRowBackground(Color.clear)
                }
            } else if items.isEmpty {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: filter.symbol)
                            .font(.largeTitle).foregroundColor(.secondary)
                        Text(catalog.apps.isEmpty ? L("Список приложений пока не прочитан.") : L("Ничего не найдено. Попробуйте другой фильтр."))
                            .font(.footnote).foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .listRowBackground(Color.clear)
                }
            } else {
                Section {
                    ForEach(items) { app in
                        FDAppRow(catalog: catalog, app: app)
                    }
                } footer: {
                    Text(L("Включите приложение, чтобы задать SDK %@. Выключите включённое — вернётся исходный SDK. Нажмите и удерживайте приложение, застрявшее на SDK %@, чтобы вернуть его на старый SDK.", FDSDKVersion.target.description, FDSDKVersion.target.description))
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Force Duo")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: Text(L("Поиск по названию или bundle ID")))
        .refreshable { await catalog.reload() }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button { catalog.selectAllLegacy() } label: { Label(L("Выбрать все старые"), systemImage: "checklist") }
                    Button { catalog.deselectAll() } label: { Label(L("Снять выбор"), systemImage: "xmark.circle") }
                    if !catalog.unknownTargetApps.isEmpty {
                        Button { confirmStuck = true } label: { Label(L("Откатить застрявшие…"), systemImage: "clock.arrow.circlepath") }
                    }
                    Divider()
                    Button { Task { await catalog.reload() } } label: { Label(L("Обновить"), systemImage: "arrow.clockwise") }
                    Button { showLog = true } label: { Label(L("Отчёт для разработчика"), systemImage: "doc.text.magnifyingglass") }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .safeAreaInset(edge: .bottom) { FDApplyBar(catalog: catalog, confirm: $confirmApply) }
        .confirmationDialog(L("Применить изменения?"), isPresented: $confirmApply, titleVisibility: .visible) {
            Button("\(L("Применить")) (\(catalog.pendingChanges.count))") { Task { await catalog.apply() } }
            Button(L("Отмена"), role: .cancel) {}
        } message: {
            Text(L("Сначала внутри Force Duo сохраняется резервная копия кэша. После применения перезапускается только Домой (respring), не телефон."))
        }
        .confirmationDialog(L("Откатить приложения на SDK %@?", FDSDKVersion.target.description), isPresented: $confirmStuck, titleVisibility: .visible) {
            Button("\(L("Пометить как старые")) (\(catalog.unknownTargetApps.count))") { catalog.markLegacy(catalog.unknownTargetApps) }
            Button(L("Отмена"), role: .cancel) {}
        } message: {
            Text(L("У Force Duo нет записей об этих приложениях, поэтому он не может отличить принудительно включённое от собранного с этим SDK. При следующем «Применить» им будет задан SDK %@. Чтобы сделать это для одного приложения — нажмите и удерживайте его в списке.", FDSDKVersion.legacyFallback.description))
        }
        .alert(L("Ошибка"), isPresented: Binding(get: { catalog.errorMessage != nil }, set: { if !$0 { catalog.errorMessage = nil } })) {
            Button(L("OK"), role: .cancel) {}
        } message: {
            Text(catalog.errorMessage ?? "")
        }
        .sheet(isPresented: Binding(get: { catalog.resultMessage != nil }, set: { if !$0 { catalog.resultMessage = nil } })) {
            FDResultSheet(catalog: catalog, mgr: mgr, message: catalog.resultMessage ?? "")
        }
        .sheet(isPresented: $showLog) {
            NavigationView { FDLogView(catalog: catalog) }
                .navigationViewStyle(.stack)
        }
        .task {
            if catalog.apps.isEmpty { await catalog.reload() }
        }
    }
}

// MARK: - Header with stats

private struct FDHeaderSection: View {
    @ObservedObject var catalog: FDAppCatalog

    var body: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "iphone.gen3.radiowaves.left.and.right")
                        .font(.title2).foregroundColor(.accentColor)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("Интерфейс iOS 27 для любого приложения")).font(.headline)
                        Text(L("Задаёт SDK %@ приложениям, собранным со старым SDK", FDSDKVersion.target.description))
                            .font(.caption).foregroundColor(.secondary)
                    }
                }
                HStack(spacing: 8) {
                    FDStatPill(value: catalog.count(.legacy), title: L("Старый SDK"), tint: .blue)
                    FDStatPill(value: catalog.count(.forced), title: L("Включено"), tint: .green)
                    FDStatPill(value: catalog.count(.native), title: L("Актуальные"), tint: .secondary)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

private struct FDStatPill: View {
    let value: Int, title: String, tint: Color
    var body: some View {
        VStack(spacing: 2) {
            Text("\(value)").font(.title3.bold().monospacedDigit()).foregroundColor(tint)
            Text(title).font(.caption2).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

// MARK: - App row

private struct FDAppRow: View {
    @ObservedObject var catalog: FDAppCatalog
    let app: FDInstalledApp

    var body: some View {
        let status = catalog.status(of: app)
        let wanted = catalog.selection.contains(app.id)
        HStack(spacing: 12) {
            FDAppIconView(catalog: catalog, id: app.id, name: app.name)
            VStack(alignment: .leading, spacing: 3) {
                Text(app.name).font(.body.weight(.medium)).lineLimit(1)
                Text(app.id).font(.caption).foregroundColor(.secondary).lineLimit(1)
                HStack(spacing: 6) {
                    FDTag(text: "SDK \(app.sdk)", tint: .secondary)
                    FDTag(text: status.label, tint: status.tint)
                    if !app.storeSigned { FDTag(text: L("Сайдлоад"), tint: .purple) }
                    if wanted && app.sdk < .target { FDTag(text: "→ \(FDSDKVersion.target)", tint: .green) }
                    if !wanted && (status == .forced || status == .revertPending) { FDTag(text: L("→ исходный"), tint: .red) }
                }
            }
            Spacer(minLength: 8)
            Toggle("", isOn: catalog.binding(for: app))
                .labelsHidden()
                .disabled(!catalog.canToggle(app))
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .onTapGesture {
            guard catalog.canToggle(app) else { return }
            catalog.binding(for: app).wrappedValue.toggle()
        }
        .contextMenu {
            if catalog.canMarkLegacy(app) {
                Button { catalog.markLegacy([app]) } label: { Label(L("Вернуть на старый SDK"), systemImage: "clock.arrow.circlepath") }
            }
            if catalog.canUnmarkLegacy(app) {
                Button { catalog.unmarkLegacy(app) } label: { Label(L("Оставить SDK %@", FDSDKVersion.target.description), systemImage: "checkmark.seal") }
            }
        }
    }
}

private struct FDTag: View {
    let text: String, tint: Color
    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 6).padding(.vertical, 2)
            .foregroundColor(tint)
            .background(tint.opacity(0.14), in: Capsule())
    }
}

private struct FDAppIconView: View {
    @ObservedObject var catalog: FDAppCatalog
    let id: String, name: String
    var body: some View {
        Group {
            if let image = catalog.icons[id] {
                Image(uiImage: image).resizable()
            } else {
                ZStack {
                    LinearGradient(colors: [.blue, .purple], startPoint: .topLeading, endPoint: .bottomTrailing)
                    Text(String(name.prefix(1)).uppercased()).font(.title3.bold()).foregroundColor(.white)
                }
            }
        }
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

// MARK: - Apply bar

private struct FDApplyBar: View {
    @ObservedObject var catalog: FDAppCatalog
    @Binding var confirm: Bool

    var body: some View {
        let pending = catalog.pendingChanges
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(pending.isEmpty ? L("Нет изменений") : "\(L("Ожидает изменений")): \(pending.count)")
                    .font(.subheadline.weight(.semibold))
                Text("\(L("Выбрано приложений")): \(catalog.selection.count)")
                    .font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                confirm = true
            } label: {
                if catalog.applying {
                    ProgressView()
                } else {
                    Label(L("Применить"), systemImage: "bolt.fill").font(.headline)
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(pending.isEmpty || catalog.applying || catalog.loading)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(.ultraThinMaterial)
    }
}

// MARK: - Result sheet

private struct FDResultSheet: View {
    @ObservedObject var catalog: FDAppCatalog
    @ObservedObject var mgr: SwissKnifeManager
    let message: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Label(L("Готово"), systemImage: "checkmark.seal.fill")
                        .font(.title2.bold()).foregroundColor(.green)
                    Text(message).textSelection(.enabled)
                    Button {
                        dismiss()
                        mgr.respring()
                    } label: {
                        Label(L("Respring"), systemImage: "sparkles").font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    if !catalog.reloadSucceeded {
                        Text(L("Если после respring интерфейс не сменился — перезагрузите телефон."))
                            .font(.footnote).foregroundColor(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }
            .navigationTitle(L("Применено"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("Закрыть")) { dismiss() } } }
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - Log

private struct FDLogView: View {
    @ObservedObject var catalog: FDAppCatalog
    @Environment(\.dismiss) private var dismiss
    private var report: String {
        "Force Duo · iOS \(UIDevice.current.systemVersion) · \(FDEngine.deviceModel())\n" + catalog.engineLog
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(L("Если что-то не работает, отправьте этот текст разработчику. Здесь только короткие коды, без персональных данных."))
                    .font(.footnote).foregroundColor(.secondary)
                Text(catalog.engineLog.isEmpty ? L("Журнал пуст.") : report)
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .navigationTitle(L("Отчёт"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button(L("Закрыть")) { dismiss() }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { UIPasteboard.general.string = report } label: { Label(L("Копировать"), systemImage: "doc.on.doc") }
            }
        }
    }
}
