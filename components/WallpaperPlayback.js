.pragma library

function coveredOutputs(windows, workspaces, screens) {
    const active = {}
    for (const workspace of workspaces)
        if (workspace.active) active[workspace.output] = workspace.workspace
    const covered = []
    for (const window of windows) {
        if (!window.fullscreen && !window.maximized) continue
        const output = window.output || (window.fullscreen ? window.entry_output : "")
        const screen = screens.find(s => s.name === output)
        const geometry = window.geometry
        if (!screen || !geometry) continue
        if (!window.pinned && window.workspace !== null && active[output] !== undefined
                && window.workspace !== active[output]) continue
        // Ocean fullscreen belongs to its output, independent of world coordinates.
        const oceanFullscreen = window.fullscreen && window.workspace === null
        const intersects = geometry.width > 0 && geometry.height > 0
            && geometry.x < screen.x + screen.width && geometry.x + geometry.width > screen.x
            && geometry.y < screen.y + screen.height && geometry.y + geometry.height > screen.y
        if ((oceanFullscreen || intersects) && !covered.includes(output)) covered.push(output)
    }
    return covered.sort()
}
