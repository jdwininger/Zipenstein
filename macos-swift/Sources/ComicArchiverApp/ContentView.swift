import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject var model: ArchiveModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Zipenstein")
                    .font(.title2)
                    .padding(.leading, 8)
                Spacer()
                Button(action: model.openArchive) { Text("Open") }
                    .keyboardShortcut("O", modifiers: [.command])
                Button(action: model.saveEditedArchiveAs) { Text("Save As…") }
                    .keyboardShortcut("S", modifiers: [.command])
            }
            .padding(.vertical, 8)

            TableHeaderView()

            List(model.entries.indices, id: \ .self) { idx in
                let entry = model.entries[idx]
                HStack(spacing: 12) {
                    // thumbnail if available
                    if let url = entry.localURL, ["jpg","jpeg","png","gif","bmp","webp"].contains(entry.type.lowercased()),
                       let img = NSImage(contentsOf: url) {
                        Image(nsImage: img)
                            .resizable()
                            .aspectRatio(3/4, contentMode: .fill)
                            .frame(width: 72, height: 96)
                            .clipped()
                            .cornerRadius(6)
                    } else {
                        Rectangle()
                            .fill(Color(NSColor.windowBackgroundColor))
                            .frame(width: 72, height: 96)
                            .cornerRadius(6)
                    }

                    Text(entry.name)
                        .frame(minWidth: 200, alignment: .leading)
                    Spacer()
                    Text(entry.sizeText)
                        .frame(width: 120, alignment: .trailing)
                    Text(entry.type)
                        .frame(width: 80, alignment: .leading)
                }
                .padding(.vertical, 6)
                .contentShape(Rectangle())
                .contextMenu {
                    Button("Rename") { model.renameEntry(at: idx) }
                    Button("Delete") { model.deleteEntry(at: idx) }
                }
                .listRowBackground(idx % 2 == 0 ? Color(.windowBackgroundColor).opacity(0.02) : Color(.windowBackgroundColor).opacity(0.0))
            }
            .listStyle(PlainListStyle())
            .padding(.bottom, 8)

            Spacer()
        }
        .padding(12)
    }
}

struct TableHeaderView: View {
    var body: some View {
        HStack(spacing: 12) {
            Text("Name").frame(minWidth: 300, alignment: .leading)
            Spacer()
            Text("Size").frame(width: 120, alignment: .trailing)
            Text("Type").frame(width: 80, alignment: .leading)
        }
        .font(.caption)
        .foregroundColor(Color.secondary)
        .padding(.vertical, 2)
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        let m = ArchiveModel()
        m.entries = [ArchiveEntry(name: "page001.jpg", size: 12345, type: "jpg"), ArchiveEntry(name: "page002.png", size: 44723, type: "png")]
        return ContentView().environmentObject(m)
    }
}
