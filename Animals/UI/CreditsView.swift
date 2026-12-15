import SwiftUI

/// Attribution for every photo and sound, as CC BY / CC BY-SA require. Plain,
/// selectable text rather than links: an app in the Kids category may only open
/// the web behind a parental gate, and text satisfies the licences just as well.
struct CreditsView: View {
    let animals: [Animal]
    let credits: [Credit]

    var body: some View {
        List {
            Section {
                Text("動物圖示：Noto Emoji（Google），SIL Open Font License 1.1；沒有 emoji 的動物（例如海馬、翠鳥）為本 App 自繪，或由該動物的照片重繪（作者與授權同下方照片）；國旗為 Noto Emoji 的 region-flags（公有領域）")
                    .font(.footnote)
            }
            ForEach(animals) { animal in
                let mine = credits.filter { $0.id == animal.id }
                if !mine.isEmpty {
                    Section(header: Text("\(animal.zh) \(animal.en)")) {
                        ForEach(mine, id: \.self) { credit in
                            VStack(alignment: .leading, spacing: 3) {
                                Text("\(credit.kind == .photo ? "照片" : "聲音")：\(credit.author.isEmpty ? "作者不詳" : credit.author)")
                                    .font(.subheadline.weight(.semibold))
                                Text("\(credit.title) · \(credit.license)")
                                    .font(.footnote)
                                Text(credit.source)
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                if !credit.licenseUrl.isEmpty {
                                    Text(credit.licenseUrl)
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .textSelection(.enabled)
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("照片與聲音來源")
    }
}
