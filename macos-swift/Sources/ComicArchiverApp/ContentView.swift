import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject var model: ArchiveModel
    @State private var editingIndex: Int? = nil
    @State private var editText: String = ""
    @State private var selectedIndex: Int? = nil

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

            HSplitView {
                // Left pane: list
                VStack(alignment: .leading, spacing: 6) {
                    TableHeaderView()

                    List(model.entries.indices, id: \ .self) { idx in
                let entry = model.entries[idx]
                HStack(spacing: 12) {
                    // enable selection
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

                    if editingIndex == idx {
                        TextField("Name", text: $editText, onCommit: {
                            model.updateEntryName(at: idx, to: editText)
                            editingIndex = nil
                        })
                        .textFieldStyle(.roundedBorder)
                        .frame(minWidth: 200)
                    } else {
                        Text(entry.name)
                            .frame(minWidth: 200, alignment: .leading)
                            .onTapGesture(count: 2) {
                                // start inline edit
                                editingIndex = idx
                                editText = entry.name
                            }
                    }
                    Spacer()
                    Text(entry.sizeText)
                        .frame(width: 120, alignment: .trailing)
                    Text(entry.type)
                        .frame(width: 80, alignment: .leading)
                }
                .onTapGesture {
                    selectedIndex = idx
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
                }
                .frame(minWidth: 420)

                // Right pane: preview area
                VStack(alignment: .leading) {
                    if let sel = selectedIndex, model.entries.indices.contains(sel) {
                        let e = model.entries[sel]
                        Group {
                            if let url = e.localURL, ["jpg","jpeg","png","gif","bmp","webp"].contains(e.type.lowercased()), let img = NSImage(contentsOf: url) {
                                Image(nsImage: img)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: 420, maxHeight: 600)
                                    .cornerRadius(8)
                            } else {
                                Rectangle()
                                    .fill(Color(NSColor.controlBackgroundColor))
                                    .frame(width: 320, height: 420)
                                    .cornerRadius(8)
                                    .overlay(Text("No preview"))
                            }
                        }
                        .padding(6)

                        HStack {
                            Text(e.name).font(.headline)
                            Spacer()
                            Button("Rename") { editingIndex = sel; editText = e.name }
                            Button("Delete") { model.deleteEntry(at: sel) }
                        }
                        Text(e.sizeText).font(.caption).foregroundColor(.secondary)
                        Text("Type: \(e.type)").font(.caption).foregroundColor(.secondary)
                    } else {
                        VStack(alignment: .center) {
                            Spacer()
                            Text("Select a file to preview").foregroundColor(.secondary)
                            Spacer()
                        }
                    }
                }
                .frame(minWidth: 320)
                .onReceive(NotificationCenter.default.publisher(for: .zipensteinDidSave)) { _ in
                    // clear selection and editing when saved
                    selectedIndex = nil
                    editingIndex = nil
                }
            }

            Spacer()
        }
        .padding(12)
        .onExitCommand {
            // cancel inline edit with Escape key
            editingIndex = nil
        }
        .overlay(
            Group {
                if model.isSaving {
                    ZStack {
                        Color.black.opacity(0.25).ignoresSafeArea()
                        VStack(spacing: 16) {
                            ProgressView()
                                .scaleEffect(1.6, anchor: .center)
                            Text("Saving archive…")
                                .font(.headline)
                                .foregroundColor(.white)
                        }
                        .padding(24)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color(.windowBackgroundColor)))
                    }
                }
            }
        )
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
