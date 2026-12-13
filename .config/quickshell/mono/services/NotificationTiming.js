// All values are milliseconds. No popup delegate owns a deadline.
function start(now, duration) {
    return { duration: duration, deadline: now + duration, remaining: duration, paused: false };
}
function left(entry, now) {
    return Math.max(0, entry.paused ? entry.remaining : entry.deadline - now);
}
function pause(entry, now, paused) {
    if (entry.paused === paused) return entry;
    const remaining = left(entry, now);
    return { duration: entry.duration, deadline: now + remaining, remaining: remaining, paused: paused };
}
function due(entries, now) {
    return Object.keys(entries).filter(k => !entries[k].paused && entries[k].deadline <= now);
}
function nextDelay(entries, now) {
    let earliest = Infinity;
    for (const key of Object.keys(entries)) {
        const entry = entries[key];
        if (!entry.paused) earliest = Math.min(earliest, entry.deadline);
    }
    return earliest === Infinity ? -1 : Math.max(1, Math.ceil(earliest - now));
}
