const previousDesktopIds = new Map();

workspace.currentDesktopChanged.connect(function (previous, current, output) {
    if (previous && previous !== current) {
        previousDesktopIds.set(output, previous.id);
    }
});

registerShortcut("Switch to Last Used Desktop", "Switch to Last Used Desktop", "Meta+Tab", function () {
    const output = workspace.activeScreen;
    const previousId = previousDesktopIds.get(output);
    const previous = workspace.desktops.find(desktop => desktop.id === previousId);
    if (previous) {
        workspace.setCurrentDesktopForScreen(previous, output);
    }
});
