// mono :: pure notification sound policy (no I/O)
.pragma library

function key(value) {
    return String(value ?? "").toLowerCase().trim()
        .replace(/\.desktop$/, "").replace(/[^a-z0-9]/g, "");
}

function canonical(value) {
    const k = key(value);
    if (["telegram", "telegramdesktop", "orgtelegramdesktop", "comtelegramdesktop", "orgtelegramdesktopdesktop"].includes(k)) return "telegram";
    if (["discord", "discorddesktop", "comdiscordappdiscord"].includes(k)) return "discord";
    if (["vesktop", "devvencordvesktop"].includes(k)) return "vesktop";
    if (["whatsapp", "whatsappdesktop", "whatsappweb", "comwhatsappwhatsapp"].includes(k)) return "whatsapp";
    return k;
}

function identities(n) {
    return [canonical(n.desktopEntry), canonical(n.appName)].filter(k => k !== "");
}

function matches(ids, apps) {
    return (apps ?? []).some(app => ids.includes(canonical(app)));
}

function soundFor(n, options) {
    if (n.lastGeneration) return "";
    const ids = identities(n);
    if (matches(ids, options.silentApps)) return "";
    if ((options.apps ?? []).length && !matches(ids, options.apps)) return "";
    const hint = (n.hints ?? {})["suppress-sound"];
    const suppressed = hint === true || hint === 1 || hint === "true" || hint === "1";
    if (suppressed && !matches(ids, options.overrideSuppressApps)) return "";
    // Critical alerts have their own global sound, unless explicitly silent.
    // Only configured local paths are played; never open a client-provided file.
    const map = options.appSounds ?? {};
    for (const app of Object.keys(map)) {
        if (ids.includes(canonical(app))) return String(map[app] ?? "");
    }
    return String((options.critical ? options.criticalSound : options.normalSound) ?? "");
}
