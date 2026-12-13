pragma Singleton
import Quickshell
import Quickshell.Hyprland

Singleton {
    id: root
    property var pending: ({})
    function key(value): string {
        return String(value ?? "").toLowerCase().replace(/\.desktop$/, "").replace(/[^a-z0-9]/g, "");
    }
    function canonical(value): string {
        const k = key(value);
        if (["telegram", "telegramdesktop", "orgtelegramdesktop", "comtelegramdesktop", "orgtelegramdesktopdesktop"].includes(k)) return "telegram";
        if (["googlechrome", "googlechromestable", "chrome", "comgooglechrome"].includes(k)) return "chrome";
        if (["code", "codeoss", "visualstudiocode", "comvisualstudiocode", "comvisualstudiocodeoss", "vscode"].includes(k)) return "vscode";
        return k;
    }
    function notification(n): void {
        const names = [canonical(n.desktopEntry), canonical(n.appName)].filter(x => x !== "");
        if (!names.length) return;
        const next = Object.assign({}, root.pending);
        const workspaces = Hyprland.workspaces?.values ?? [];
        for (const w of workspaces) {
            if (w.id <= 0 || w.active) continue;
            for (const t of (w.toplevels?.values ?? [])) {
                const info = t.lastIpcObject ?? {};
                const keys = [t.wayland?.appId, info.class, info.initialClass].map(x => canonical(x)).filter(x => x !== "");
                if (keys.some(x => names.includes(x))) { next[w.id] = true; break; }
            }
        }
        root.pending = next;
    }
    function clear(id): void {
        if (!root.pending[id]) return;
        const next = Object.assign({}, root.pending);
        delete next[id];
        root.pending = next;
    }
    readonly property var activeIds: (Hyprland.workspaces?.values ?? []).filter(w => w.active).map(w => w.id)
    onActiveIdsChanged: {
        for (const id of root.activeIds) root.clear(id);
    }
    readonly property var existingIds: (Hyprland.workspaces?.values ?? []).map(w => w.id)
    onExistingIdsChanged: {
        for (const id of Object.keys(root.pending)) if (!root.existingIds.includes(Number(id))) root.clear(id);
    }
}
