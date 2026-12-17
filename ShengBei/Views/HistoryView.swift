import SwiftUI
import Foundation

/// 历史记录页：展示本机保存的掷筊记录，可单条删除或全部清空。
@MainActor
struct HistoryView: View {
    @StateObject private var vm: HistoryViewModel
    @State private var showClearConfirm = false

    init(store: LocalHistoryStore) {
        _vm = StateObject(wrappedValue: HistoryViewModel(store: store))
    }

    var body: some View {
        Group {
            if vm.records.isEmpty {
                ContentUnavailableView {
                    Label("还没有掷筊记录", systemImage: "clock.arrow.circlepath")
                } description: {
                    Text("完成一次两掷后，问题、结果和输入方式会保存在这里，只存在本机。")
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(vm.records) { record in
                            HistoryCard(record: record) {
                                vm.delete(record)
                            }
                        }
                    }
                    .padding(.horizontal, Theme.pagePadding)
                    .padding(.vertical, 12)
                }
            }
        }
        .pageBackground()
        .navigationTitle("历史记录")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !vm.records.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("清空", role: .destructive) {
                        showClearConfirm = true
                    }
                }
            }
        }
        .confirmationDialog("清空全部历史记录？", isPresented: $showClearConfirm, titleVisibility: .visible) {
            Button("清空全部", role: .destructive) {
                vm.clearAll()
            }
            Button("取消", role: .cancel) { }
        } message: {
            Text("清空后无法恢复。")
        }
        .onAppear {
            vm.refresh()
        }
    }
}

private struct HistoryCard: View {
    let record: HistoryRecord
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Text(record.result.title)
                    .font(.system(.title3, design: .serif, weight: .heavy))
                    .foregroundStyle(record.result.tint)

                PillTag(
                    text: record.result.patternText,
                    tint: Theme.textSecondary,
                    background: Theme.surfaceMuted
                )

                PillTag(
                    text: record.sourceDisplay,
                    tint: record.source == .simulated ? Theme.warning : Theme.textSecondary,
                    background: record.source == .simulated ? Theme.warning.opacity(0.14) : Theme.surfaceMuted
                )

                Spacer(minLength: 2)

                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.textTertiary)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("删除这条记录")
            }

            Text(record.questionDisplay)
                .font(.system(.body, design: .serif, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("第 1 杯 \(record.firstFace.title) · 第 2 杯 \(record.secondFace.title)")
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Text(record.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
            }
        }
        .cardStyle(padding: 16)
        .accessibilityElement(children: .contain)
    }
}
