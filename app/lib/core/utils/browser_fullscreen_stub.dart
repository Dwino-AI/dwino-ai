/// Native platforms have no browser full screen.
void setBrowserFullscreen(bool on) {}

/// Never calls [onExit] on native platforms. Returns the function that stops listening.
void Function() onBrowserFullscreenExit(void Function() onExit) => () {};
