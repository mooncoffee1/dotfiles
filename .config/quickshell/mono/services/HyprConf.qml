pragma Singleton

//  mono :: live hyprland configuration
//
//  Two jobs: apply a change now, and remember it for next login.
//
//  Applying is `hyprctl eval`, which runs real Lua against the running
//  compositor. `hyprctl keyword` is dead on 0.57 - it answers "Use
//  eval." to everything - and eval returns a cheerful ok for code that
//  did nothing at all, so only real hl.* calls are sent here.
//
//  Remembering is a file of our own: ~/.config/hypr/mono/monitors.lua,
//  written by this shell and never by hand. A settings panel that edits
//  look.lua or input.lua would sooner or later eat the comments in them,
//  and those comments are the only record of why anything is the way it
//  is. One generated file, one require line, nothing else touched.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string dir: Quickshell.env("HOME") + "/.config/hypr/mono"
    readonly property string path: root.dir + "/monitors.lua"
    readonly property string requireLine: 'pcall(require, "mono.monitors")'

    //  output name -> the lua table body we last applied
    property var rules: ({})
    property string note: ""

    //  True once the generated file is actually required by the config.
    //  Until then everything here lasts until the next reload.
    property bool wired: false

    //  Not eval(). That is a reserved identifier in JavaScript, and QML
    //  refuses it as a method name outright - "Illegal method name" - which
    //  takes the whole singleton down, and every singleton that imports it
    //  with it, and then the bar, and then the shell.
    function run(lua: string): void {
        Quickshell.execDetached(["hyprctl", "eval", lua]);
    }

    //  Lua string literals escape the same way JSON ones do for anything
    //  that can appear in a monitor name or a mode, and this does not
    //  need a regex to read.
    function quote(s: string): string {
        return JSON.stringify(String(s));
    }

    //  opts: { mode, position, scale, transform, vrr, disabled }
    function applyMonitor(output: string, opts): void {
        const parts = ["output = " + root.quote(output)];
        if (opts.mode !== undefined)
            parts.push("mode = " + root.quote(opts.mode));
        if (opts.position !== undefined)
            parts.push("position = " + root.quote(opts.position));
        if (opts.scale !== undefined)
            parts.push("scale = " + (typeof opts.scale === "string"
                ? root.quote(opts.scale) : Number(opts.scale)));
        if (opts.transform !== undefined)
            parts.push("transform = " + Number(opts.transform));
        if (opts.disabled !== undefined)
            parts.push("disabled = " + (opts.disabled ? "true" : "false"));

        const body = "{ " + parts.join(", ") + " }";
        root.run("hl.monitor(" + body + ")");

        const next = Object.assign({}, root.rules);
        next[output] = body;
        root.rules = next;
        save.restart();
    }

    //  Lua identifiers only: tap-to-click has a dash in it and has to be
    //  written ["tap-to-click"], which is the sort of thing that silently
    //  produces a table nobody reads. Checked character by character
    //  rather than with a regex, because this file is also read by the
    //  balance checker and that does not understand regex literals.
    function isIdentifier(k: string): bool {
        if (k.length === 0)
            return false;
        for (let i = 0; i < k.length; i++) {
            const c = k.charAt(i);
            const letter = (c >= "a" && c <= "z") || (c >= "A" && c <= "Z") || c === "_";
            const digit = c >= "0" && c <= "9";
            if (!letter && !(digit && i > 0))
                return false;
        }
        return true;
    }

    //  `path` is dotted, as hyprctl spells it: input.touchpad.natural_scroll
    //  Built from the inside out, so the braces cannot come out uneven -
    //  which is exactly what a hand-assembled string did.
    function applyConfig(path: string, value): void {
        const keys = String(path).split(".");
        if (keys.length === 0)
            return;
        let body = typeof value === "string" ? root.quote(value)
            : typeof value === "boolean" ? (value ? "true" : "false")
            : String(Number(value));
        for (let i = keys.length - 1; i >= 0; i--) {
            const k = keys[i];
            const name = root.isIdentifier(k) ? k : "[" + root.quote(k) + "]";
            body = "{ " + name + " = " + body + " }";
        }
        const lua = "hl.config(" + body + ")";
        root.run(lua);

        const next = Object.assign({}, root.rules);
        next["config:" + path] = lua;
        root.rules = next;
        save.restart();
    }

    function forget(): void {
        root.rules = ({});
        save.restart();
    }

    function render(): string {
        const lines = [
            "--  mono :: generated",
            "--",
            "--  Written by the settings window. Hand edits are lost the next",
            "--  time anything in there is changed - put your own monitor and",
            "--  input settings in look.lua or input.lua instead.",
            ""
        ];
        const keys = Object.keys(root.rules).sort();
        for (let i = 0; i < keys.length; i++) {
            const value = root.rules[keys[i]];
            lines.push(keys[i].indexOf("config:") === 0
                ? value
                : "hl.monitor(" + value + ")");
        }
        return lines.join("\n") + "\n";
    }

    Timer {
        id: save

        interval: 500

        onTriggered: {
            file.setText(root.render());
            check.running = true;
        }
    }

    FileView {
        id: file

        path: root.path
        blockLoading: true
        blockWrites: true
        printErrors: false
    }

    //  Is the generated file actually reached from the config? grep rather
    //  than assume: a panel that silently does nothing after a reboot is
    //  worse than one that says it is not wired up yet.
    Process {
        id: check

        running: true
        command: ["sh", "-c",
            "grep -rqs 'mono.monitors' \"$HOME/.config/hypr\" --include='*.lua' --include='*.conf' && echo yes; true"]

        stdout: StdioCollector {
            id: checkOut

            onStreamFinished: root.wired = String(checkOut.text).indexOf("yes") >= 0
        }
    }
}
