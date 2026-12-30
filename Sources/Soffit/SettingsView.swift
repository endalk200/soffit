import AppKit
import SoffitCore
import SwiftUI

struct SettingsView: View {
  let model: AppModel

  var body: some View {
    Form {
      if let failure = model.controller.failure {
        Section {
          Label(failure.message, systemImage: "exclamationmark.triangle.fill")
            .symbolRenderingMode(.multicolor)
        }
      }
      if model.access != .full { permission }
      apps
      behavior
    }
    .formStyle(.grouped)
    .frame(width: 460)
    .frame(minHeight: 420, idealHeight: 620)
    .task {
      model.findIcons()
      while !Task.isCancelled {
        try? await Task.sleep(for: .seconds(1))
        model.refreshPermissions()
      }
    }
  }

  private var permission: some View {
    Section {
      VStack(alignment: .leading, spacing: 8) {
        if model.access == .limited {
          Text("Soffit can see only some apps").font(.headline)
          Text(
            "Icons of the apps you did not choose are missing from this list. The clock may not open Notification Center while icons are hidden. To see them all, remove Soffit in “\(MenuBarAccess.settingName)”, add it again, and choose Override System Protections."
          )
        } else {
          Text("Let Soffit find your icons").font(.headline)
          Text("1. Open System Settings. It shows “\(MenuBarAccess.settingName)”.")
          Text("2. Click + and choose Soffit from Applications.")
          Text("3. Choose Override System Protections, and confirm.")
          Text(
            "macOS describes this as full control of your Mac. Soffit uses it only to see which apps have icons, and to open Notification Center while icons are hidden."
          )
          .font(.callout).foregroundStyle(.secondary)
        }
        Button("Open System Settings") { MenuBarAccess.openSettings() }
      }
      .fixedSize(horizontal: false, vertical: true)
    }
  }

  private var apps: some View {
    Section {
      if model.rows.isEmpty {
        Text(model.access == .none ? "Your apps appear here after that." : "No icons found yet.")
          .foregroundStyle(.secondary)
      }
      ForEach(model.rows) { row in
        Toggle(isOn: isShown(row)) {
          HStack(spacing: 10) {
            Image(nsImage: icon(of: row.id)).resizable().frame(width: 24, height: 24)
              .accessibilityHidden(true)
            VStack(alignment: .leading) {
              Text(row.name)
              if let note = row.note {
                Text(text(for: note)).font(.caption).foregroundStyle(.secondary)
              }
            }
          }
        }
      }
    } header: {
      HStack {
        Text("Show in the menu bar")
        Spacer()
        if model.finder.isSearching {
          ProgressView().controlSize(.small)
        } else {
          Button("Find Icons", systemImage: "arrow.clockwise") {
            Task { await model.finder.search() }
          }
          .labelStyle(.iconOnly)
          .buttonStyle(.borderless)
          .disabled(model.access == .none)
          .help("Look for more icons. The menu bar flickers for a moment.")
        }
      }
    } footer: {
      Text("To show or hide Apple’s own icons, use System Settings › Menu Bar.")
        .font(.caption).foregroundStyle(.secondary)
    }
  }

  private var behavior: some View {
    Section("After you show hidden icons") {
      Picker("Hide them again", selection: rehideDelay) {
        ForEach([5, 10, 30, 60], id: \.self) { Text("After \($0) seconds").tag(Int?.some($0)) }
        Divider()
        Text("Only when I click").tag(Int?.none)
      }
      LabeledContent {
        ShortcutRecorder(
          shortcut: model.settings.shortcut, onRecording: model.setRecordingShortcut,
          onChange: model.setShortcut)
      } label: {
        Text("Shortcut to show or hide")
        if model.shortcut.isRejected {
          Text("macOS did not accept this shortcut. Choose a different one.")
        }
      }
      Toggle(isOn: opensAtLogin) {
        Text("Open Soffit when you log in")
        if let note = model.loginItem.note { Text(note) }
      }
    }
  }

  private func isShown(_ row: AppRow) -> Binding<Bool> {
    Binding {
      !row.isHidden
    } set: {
      model.controller.setHidden(!$0, app: row.id)
    }
  }

  private var rehideDelay: Binding<Int?> {
    Binding {
      model.settings.rehideDelay
    } set: {
      model.controller.setRehideDelay($0)
    }
  }

  private var opensAtLogin: Binding<Bool> {
    Binding {
      model.loginItem.isEnabled
    } set: {
      model.loginItem.setEnabled($0)
    }
  }

  private func text(for note: AppRow.Note) -> String {
    switch note {
    case .notRunning: "Not running"
    case .hiddenWithOthers:
      "Not in the Applications folder, so macOS hides it when Soffit hides any app"
    }
  }

  private func icon(of bundleID: String) -> NSImage {
    let workspace = NSWorkspace.shared
    return workspace.urlForApplication(withBundleIdentifier: bundleID)
      .map { workspace.icon(forFile: RunningApp.outermostApp(of: $0.path)) }
      ?? workspace.icon(for: .applicationBundle)
  }
}
