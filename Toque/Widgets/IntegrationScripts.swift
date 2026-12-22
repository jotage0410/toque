// The `toque` command line tool, written to <support>/bin/toque on every launch.
//
// It is a JavaScript for Automation script (osascript ships with every Mac), so it needs nothing installed.
// set/clear write channel files directly (no round trip through the app); the other commands go through
// the toque:// URL scheme. `toque claude-hook` is the Claude Code hook: it reads the hook event on stdin and
// writes the session's state to channels/claude-code/<session>.json.

import AppKit

enum IntegrationScripts {
    static var binFolder: URL { URL(fileURLWithPath: appSupportDirectory).appendingPathComponent("bin", isDirectory: true) }
    static var cli: URL { binFolder.appendingPathComponent("toque") }

    static func install() {
        // toque:// belongs to this app, even when an older build that also declares it is still on disk.
        if let bundleId = Bundle.main.bundleIdentifier {
            LSSetDefaultHandlerForURLScheme(urlScheme as CFString, bundleId as CFString)
        }
        try? FileManager.default.createDirectory(at: binFolder, withIntermediateDirectories: true)
        let script = cliSource
            .replacingOccurrences(of: "__SUPPORT__", with: appSupportDirectory)
            .replacingOccurrences(of: "__SCHEME__", with: urlScheme)
            .replacingOccurrences(of: "__APP__", with: Bundle.main.executablePath ?? "")
        guard (try? String(contentsOf: cli, encoding: .utf8)) != script else { return }
        try? script.write(to: cli, atomically: true, encoding: .utf8)
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: cli.path)
    }

    /// The first URL scheme in Info.plist (toque).
    static var urlScheme: String {
        let types = Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]]
        return (types?.first?["CFBundleURLSchemes"] as? [String])?.first ?? "toque"
    }

    /// Claude Code settings that send every session event to the bar (merge into ~/.claude/settings.json).
    static var claudeHookSettings: String {
        let command = "\"\(cli.path)\" claude-hook"
        let hook: [String: Any] = ["type": "command", "command": command, "timeout": 5]
        var hooks: [String: Any] = [:]
        for event in ["SessionStart", "UserPromptSubmit", "Notification", "Stop", "SessionEnd"] {
            hooks[event] = [["hooks": [hook]]]
        }
        for event in ["PreToolUse", "PostToolUse"] {
            hooks[event] = [["matcher": "*", "hooks": [hook]]]
        }
        let data = (try? JSONSerialization.data(withJSONObject: ["hooks": hooks], options: [.prettyPrinted, .sortedKeys])) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    private static let cliSource = #"""
    #!/usr/bin/osascript -l JavaScript
    // toque: talk to the Toque Touch Bar app.
    //
    //   toque set <id> [title] [--icon NAME] [--color #RRGGBB] [--background #RRGGBB]
    //                         [--state idle|busy|attention|done] [--progress 0..1] [--expires SECONDS] [--open URL]
    //   toque clear <id>
    //   toque toast <text> [--seconds N]
    //   toque theme <name|preset>
    //   toque reload
    //   toque bar [on|off|toggle]  the bar on screen, above the Dock
    //   toque ask <prompt> [--input clipboard|selection] [--output bar|clipboard] [--model haiku]
    //   toque claude-hook          Claude Code hook: reads the event on stdin
    //
    // Channels live in __SUPPORT__/channels; a {"type": "channel", "id": "<id>"} item shows one.

    ObjC.import('Foundation');
    ObjC.import('stdlib'); // $.exit
    var SUPPORT = '__SUPPORT__';
    var SCHEME = '__SCHEME__';
    var APP = '__APP__';

    function write(path, text) {
      var dir = $(path).stringByDeletingLastPathComponent;
      $.NSFileManager.defaultManager.createDirectoryAtPathWithIntermediateDirectoriesAttributesError(dir, true, $(), null);
      $(text).writeToFileAtomicallyEncodingError(path, true, $.NSUTF8StringEncoding, null);
    }

    function remove(path) { $.NSFileManager.defaultManager.removeItemAtPathError(path, null); }

    function env(name) {
      var value = $.NSProcessInfo.processInfo.environment.objectForKey(name);
      return value.isNil() ? null : ObjC.unwrap(value);
    }

    function validId(id) { return /^[A-Za-z0-9._-]+(\/[A-Za-z0-9._-]+)?$/.test(id) && id.indexOf('..') < 0; }

    function openURL(command, params) {
      var query = Object.keys(params).filter(function (k) { return params[k] !== undefined && params[k] !== null; })
        .map(function (k) { return k + '=' + encodeURIComponent(String(params[k])); }).join('&');
      var app = Application.currentApplication();
      app.includeStandardAdditions = true;
      app.doShellScript('/usr/bin/open -g ' + quoted(SCHEME + '://' + command + (query ? '?' + query : '')));
    }

    function quoted(s) { return "'" + String(s).replace(/'/g, "'\\''") + "'"; }

    function parse(args) {
      var options = {}, rest = [];
      for (var i = 0; i < args.length; i++) {
        if (args[i].indexOf('--') === 0) { options[args[i].slice(2)] = args[i + 1]; i++; } else { rest.push(args[i]); }
      }
      return { options: options, rest: rest };
    }

    // The app itself reads the file and prints every mistake; it does not open.
    function check(file) {
      if (!$.NSFileManager.defaultManager.isExecutableFileAtPath(APP)) {
        throw new Error('Toque is not at ' + APP + ' any more: open it once and try again');
      }
      var task = $.NSTask.alloc.init;
      task.launchPath = APP;
      task.arguments = $(file ? ['--check', file] : ['--check']);
      task.launch;
      task.waitUntilExit;
      $.exit(task.terminationStatus);
    }

    function claudeHook() {
      var data = $.NSFileHandle.fileHandleWithStandardInput.readDataToEndOfFile;
      var text = ObjC.unwrap($.NSString.alloc.initWithDataEncoding(data, $.NSUTF8StringEncoding));
      var event = {};
      try { event = JSON.parse(text || '{}'); } catch (e) { return; }
      var session = String(event.session_id || 'default').replace(/[^A-Za-z0-9._-]/g, '');
      var file = SUPPORT + '/channels/claude-code/' + session + '.json';
      var name = event.hook_event_name;
      if (name === 'SessionEnd') { remove(file); return; }
      var previous = {};
      try { previous = JSON.parse(ObjC.unwrap($.NSString.stringWithContentsOfFileEncodingError(file, $.NSUTF8StringEncoding, null)) || '{}'); } catch (e) {}
      var terminals = { 'Apple_Terminal': 'com.apple.Terminal', 'iTerm.app': 'com.googlecode.iterm2', 'vscode': 'com.microsoft.VSCode',
                        'ghostty': 'com.mitchellh.ghostty', 'WarpTerminal': 'dev.warp.Warp-Stable', 'WezTerm': 'com.github.wez.wezterm' };
      var state = { cwd: event.cwd || previous.cwd, app: env('__CFBundleIdentifier') || terminals[env('TERM_PROGRAM')] || previous.app,
                    event: name, updated: Date.now() / 1000 };
      if (name === 'SessionStart') { state.state = 'idle'; }
      else if (name === 'UserPromptSubmit') { state.state = 'busy'; }
      else if (name === 'PreToolUse') { state.state = 'busy'; state.tool = event.tool_name; }
      else if (name === 'PostToolUse') { state.state = 'busy'; }
      else if (name === 'Notification') { state.state = 'attention'; state.message = event.message; }
      else if (name === 'Stop') { state.state = 'done'; }
      else { state.state = previous.state || 'idle'; }
      write(file, JSON.stringify(state));
    }

    function run(argv) {
      var command = argv[0], p = parse(argv.slice(1)), o = p.options;
      try {
        if (command === 'claude-hook') { claudeHook(); }
        else if (command === 'set') {
          var id = p.rest[0];
          if (!id || !validId(id)) { throw new Error('usage: toque set <id> [title] [--icon NAME] ...'); }
          var value = {};
          if (p.rest.length > 1) { value.title = p.rest.slice(1).join(' '); }
          ['icon', 'color', 'background', 'state', 'open', 'title'].forEach(function (k) { if (o[k] !== undefined) { value[k] = o[k]; } });
          ['progress', 'expires'].forEach(function (k) { if (o[k] !== undefined) { value[k] = parseFloat(o[k]); } });
          write(SUPPORT + '/channels/' + id + '.json', JSON.stringify(value, null, 2));
        }
        else if (command === 'clear') {
          if (!p.rest[0] || !validId(p.rest[0])) { throw new Error('usage: toque clear <id>'); }
          remove(SUPPORT + '/channels/' + p.rest[0] + '.json');
        }
        else if (command === 'toast') { openURL('toast', { text: p.rest.join(' '), seconds: o.seconds }); }
        else if (command === 'theme') { openURL('theme', { use: p.rest[0] || 'preset' }); }
        else if (command === 'reload') { openURL('reload', {}); }
        else if (command === 'check') { check(p.rest[0]); }
        else if (command === 'bar') {
          var show = p.rest[0] || 'toggle';
          if (['on', 'off', 'toggle'].indexOf(show) < 0) { throw new Error('usage: toque bar [on|off|toggle]'); }
          openURL('bar', { show: show });
        }
        else if (command === 'ask') { openURL('ask', { prompt: p.rest.join(' '), input: o.input, output: o.output || 'bar', model: o.model }); }
        else { throw new Error('commands: set, clear, toast, theme, check, reload, bar, ask, claude-hook'); }
      } catch (e) {
        if (command === 'claude-hook') { return; } // never get in Claude Code's way
        console.log(String(e.message || e));
        $.exit(1);
      }
    }
    """#
}

// MARK: - Claude Code menu

extension AppDelegate {
    func claudeMenuItem() -> NSMenuItem {
        let submenu = NSMenu()
        let copy = NSMenuItem(title: NSLocalizedString("Copy Hook Settings", bundle: L10n.bundle, comment: "Claude Code menu"), action: #selector(copyClaudeHooks(_:)), keyEquivalent: "")
        copy.target = self
        submenu.addItem(copy)
        let install = NSMenuItem(title: NSLocalizedString("Install Hooks in Claude Code…", bundle: L10n.bundle, comment: "Claude Code menu"), action: #selector(installClaudeHooks(_:)), keyEquivalent: "")
        install.target = self
        submenu.addItem(install)
        submenu.addItem(NSMenuItem.separator())
        let channels = NSMenuItem(title: NSLocalizedString("Open Channels Folder", bundle: L10n.bundle, comment: "Claude Code menu"), action: #selector(openChannelsFolder(_:)), keyEquivalent: "")
        channels.target = self
        submenu.addItem(channels)
        let item = NSMenuItem(title: "Claude Code", action: nil, keyEquivalent: "")
        item.submenu = submenu
        return item
    }

    @objc func copyClaudeHooks(_: Any?) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(IntegrationScripts.claudeHookSettings, forType: .string)
    }

    @objc func openChannelsFolder(_: Any?) {
        Channels.shared.start()
        NSWorkspace.shared.open(Channels.shared.folder)
    }

    /// Adds the Toque hook to every session event in ~/.claude/settings.json, after asking, keeping a backup
    /// and leaving the user's other hooks alone. Running it again changes nothing.
    @objc func installClaudeHooks(_: Any?) {
        let settingsURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/settings.json")
        let alert = NSAlert()
        alert.messageText = NSLocalizedString("Show Claude Code on the Touch Bar?", bundle: L10n.bundle, comment: "Install hooks alert")
        alert.informativeText = String(format: NSLocalizedString("Toque adds a hook to %@ that tells the bar when a session is working, needs you or is done. Your other settings stay as they are, and a backup is saved next to the file.", bundle: L10n.bundle, comment: "Install hooks alert; %@ = path"), settingsURL.path)
        alert.addButton(withTitle: NSLocalizedString("Install", bundle: L10n.bundle, comment: "Install hooks alert"))
        alert.addButton(withTitle: NSLocalizedString("Cancel", bundle: L10n.bundle, comment: "Install hooks alert"))
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        IntegrationScripts.install()
        var settings: [String: Any] = [:]
        if let data = try? Data(contentsOf: settingsURL) {
            guard let parsed = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                let error = NSAlert()
                error.messageText = NSLocalizedString("~/.claude/settings.json could not be read, so nothing was changed. Use Copy Hook Settings and paste them by hand.", bundle: L10n.bundle, comment: "Install hooks error")
                error.runModal()
                return
            }
            settings = parsed
            try? data.write(to: settingsURL.appendingPathExtension("toque-backup"))
        }
        let ours = (try? JSONSerialization.jsonObject(with: Data(IntegrationScripts.claudeHookSettings.utf8))) as? [String: Any]
        var hooks = settings["hooks"] as? [String: Any] ?? [:]
        for (event, entries) in (ours?["hooks"] as? [String: Any] ?? [:]) {
            var list = hooks[event] as? [[String: Any]] ?? []
            let already = list.contains { entry in
                (entry["hooks"] as? [[String: Any]] ?? []).contains { ($0["command"] as? String)?.contains("claude-hook") == true }
            }
            if !already, let add = entries as? [[String: Any]] { list += add }
            hooks[event] = list
        }
        settings["hooks"] = hooks
        try? FileManager.default.createDirectory(at: settingsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let data = try? JSONSerialization.data(withJSONObject: settings, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) {
            try? data.write(to: settingsURL, options: .atomic)
        }
    }
}

// MARK: - First launch: bring an MTMR setup along

enum SupportFolder {
    /// True after `importFromMTMR()` brought an MTMR setup along on this launch (the welcome window says so).
    private(set) static var importedFromMTMR = false

    /// On the first launch, copies the user's MTMR preset, fonts, images and own themes into Toque's folder.
    /// Only those: never MTMR's other folders, which may hold private files.
    static func importFromMTMR() {
        let fm = FileManager.default
        let toque = URL(fileURLWithPath: appSupportDirectory)
        let mtmr = toque.deletingLastPathComponent().appendingPathComponent("MTMR", isDirectory: true)
        guard !fm.fileExists(atPath: toque.path), fm.fileExists(atPath: mtmr.appendingPathComponent("items.json").path) else { return }
        importedFromMTMR = true
        try? fm.createDirectory(at: toque, withIntermediateDirectories: true)
        let entries = (try? fm.contentsOfDirectory(at: mtmr, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
        for url in entries {
            let name = url.lastPathComponent
            let isFolder = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
            let wanted = isFolder ? ["fonts", "fontes"].contains(name)
                : ["json", "png", "jpg", "jpeg", "pdf", "svg", "woff2", "ttf", "otf"].contains(url.pathExtension.lowercased())
            if wanted { try? fm.copyItem(at: url, to: toque.appendingPathComponent(name)) }
        }
        // The user's own themes (the examples are rewritten anyway).
        let themes = mtmr.appendingPathComponent("themes", isDirectory: true)
        for url in (try? fm.contentsOfDirectory(at: themes, includingPropertiesForKeys: nil)) ?? [] where url.pathExtension == "json" {
            let target = toque.appendingPathComponent("themes", isDirectory: true)
            try? fm.createDirectory(at: target, withIntermediateDirectories: true)
            try? fm.copyItem(at: url, to: target.appendingPathComponent(url.lastPathComponent))
        }
        NSLog("Toque: imported the MTMR setup from \(mtmr.path)")
    }
}
