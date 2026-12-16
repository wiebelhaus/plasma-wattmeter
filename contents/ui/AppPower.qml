import QtQuick
import org.kde.plasma.plasma5support as P5Support

// Estimates how many watts each app is using. Nothing measures this directly, so:
// the measured whole-laptop draw, minus an idle floor (screen, Wi-Fi, SSD...), is
// shared out by how busy each app kept the CPU and GPU over the last ~30 seconds.
Item {
    id: est
    property bool active: false          // the feature is turned on
    property bool visibleNow: false      // popup open: sample faster. Otherwise sample slowly
                                         // in the background, so the list is ready on opening
    property var powerHistory: []        // whole-laptop W, one value per widget update
    property int historyInterval: 2      // seconds between those values
    property bool pluggedIn: false

    property bool failed: false          // sampler can't run (e.g. no python3)
    property bool measured: false        // at least one interval has been compared
    property bool hasWatts: false        // false: only the ranking is known
    property var topApps: []                 // [{ name, icon, watts }], highest first
    property real otherW: NaN
    property int maxRows: 0              // most rows since opening, so the popup never shrinks

    readonly property string script: Qt.resolvedUrl("../code/apps.py").toString().replace(/^file:\/\//, "")
    readonly property int maxApps: 4
    readonly property real minWatts: 0.3
    // Measured on a Core Ultra Series 3: a fully busy GPU costs about as much as 5 busy cores.
    readonly property real gpuWeight: 5
    // No busy core was seen to cost less than this, even on Power Save.
    readonly property real minWattsPerCore: 0.7

    property var _last: null
    property var _intervals: []
    property real _floorW: NaN

    function recentPower() {
        const n = Math.max(3, Math.round(30 / Math.max(1, historyInterval)));
        const v = powerHistory.slice(-n).filter(x => x !== null && !isNaN(x));
        return v.length >= Math.min(3, n) ? v.reduce((a, b) => a + b, 0) / v.length : NaN;
    }

    // The idle floor is the lowest 30-second average seen. It creeps up by 1 W an hour
    // so that a brighter screen is eventually learned too.
    onPowerHistoryChanged: {
        const p = recentPower();
        if (isNaN(p)) return;
        _floorW = isNaN(_floorW) ? p : Math.min(p, _floorW + historyInterval / 3600);
    }
    onPluggedInChanged: _floorW = NaN
    onActiveChanged: {
        _last = null;
        _intervals = [];
        measured = false;
        topApps = [];
        otherW = NaN;
        maxRows = 0;
    }
    onVisibleNowChanged: {
        maxRows = topApps.length;
        if (visibleNow && active) sample();
    }

    function sample() {
        exec.connectSource("python3 -I -S '" + script + "'");
    }

    function ingest(text) {
        if (!active) return;
        let s;
        try { s = JSON.parse(text); } catch (e) { failed = true; return; }
        failed = false;
        const p = _last;
        _last = s;
        if (!p || s.t <= p.t) return;

        // Activity of each app in this interval, in busy-core seconds
        const apps = {};
        let gpu = 0;
        for (const key of Object.keys(s.apps)) {
            const a = s.apps[key], before = p.apps[key] ? p.apps[key].units : {};
            let cpuS = 0, gpuS = 0;
            for (const path of Object.keys(a.units)) {
                const now = a.units[path], old = before[path] || [0, 0, {}];
                cpuS += Math.max(0, now[0] - old[0]) / 1e6;
                gpuS += Math.max(0, now[1] - old[1]) / 1e9;
                for (const eng of Object.keys(now[2])) {
                    const elapsed = s.gpuTotal[eng] - (p.gpuTotal[eng] || 0);
                    if (p.gpuTotal[eng] && elapsed > 0)
                        gpuS += Math.min(1, Math.max(0, now[2][eng] - (old[2][eng] || 0)) / elapsed) * (s.t - p.t) / 1000;
                }
            }
            gpu += gpuS;
            const busy = cpuS + gpuWeight * gpuS;
            if (busy > 0) apps[key] = { name: a.name, icon: a.icon, busy: busy };
        }
        let joules = NaN;
        if (s.psys !== null && p.psys !== null)
            joules = (s.psys - p.psys + (s.psys < p.psys ? s.psysMax : 0)) / 1e6;
        const list = _intervals.concat([{ secs: (s.t - p.t) / 1000, joules: joules, apps: apps,
                                          busy: Math.max(0, s.cpu - p.cpu) / 1e6 + gpuWeight * gpu }]);
        // Keep just enough intervals to cover the last 30 seconds
        let covered = 0, first = list.length;
        while (first > 0 && covered < 29) covered += list[--first].secs;
        _intervals = list.slice(first);
        estimate();
    }

    function estimate() {
        let secs = 0, joules = 0, busy = 0;
        const sum = {};
        for (const iv of _intervals) {
            secs += iv.secs;
            joules += iv.joules;
            busy += iv.busy;
            for (const key of Object.keys(iv.apps)) {
                if (!sum[key]) sum[key] = { name: iv.apps[key].name, icon: iv.apps[key].icon, busy: 0 };
                sum[key].busy += iv.apps[key].busy;
            }
        }
        const totalW = isNaN(joules) ? recentPower() : joules / secs;
        const cores = busy / secs;
        hasWatts = !isNaN(totalW);

        let activeW = 0;
        if (hasWatts) {
            const least = Math.min(totalW, cores * minWattsPerCore);
            if (isNaN(_floorW) || _floorW > totalW - least) _floorW = totalW - least;
            activeW = totalW - _floorW;
        }
        const list = Object.keys(sum).map(key => ({
            name: sum[key].name, icon: sum[key].icon,
            cores: sum[key].busy / secs,
            watts: hasWatts && busy > 0 ? activeW * sum[key].busy / busy : NaN
        })).filter(a => hasWatts ? a.watts >= minWatts : a.cores >= 0.1)
           .sort((a, b) => b.cores - a.cores).slice(0, maxApps);
        otherW = hasWatts ? Math.max(0, totalW - list.reduce((t, a) => t + a.watts, 0)) : NaN;
        maxRows = Math.max(maxRows, list.length);
        topApps = list;
        measured = true;
    }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            disconnectSource(source);
            est.ingest(data["stdout"]);
        }
    }
    Timer {
        interval: !est.measured ? 3000 : est.visibleNow ? 5000 : 15000
        running: est.active
        repeat: true
        triggeredOnStart: true
        onTriggered: est.sample()
    }
}
