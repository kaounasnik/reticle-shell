import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "."
import "../components"
import "../services"

Scope {
    id: detachedHost

    PanelWindow {
        id: detachedOverlay

        readonly property bool hasDetached: ShellState.detachedIds.length > 0
        readonly property bool exclusiveOverlayOpen: ShellState.controlCenterOpen
            || ShellState.launcherOpen
            || ShellState.wallpaperCarouselOpen
            || ShellState.powerOverlayOpen
            || ShellState.brightnessOverlayOpen
            || ShellState.clipboardOverlayOpen
            || ShellState.screenshotHudOpen
            || ShellState.emojiOverlayOpen
            || ShellState.screenLocked
            || ShellState.polkitOpen

        readonly property int logicalW: width > 100
            ? Math.floor(width)
            : ((screen && screen.width > 0) ? Math.floor(screen.width) : 1600)
        readonly property int logicalH: height > 100
            ? Math.floor(height)
            : ((screen && screen.height > 0) ? Math.floor(screen.height) : 1000)
        readonly property int safeMargin: 8

        property int topZ: 10
        property bool anyCardDragging: false
        property list<Region> cardMaskRegions

        visible: hasDetached && !ShellState.screenLocked
        color: "transparent"

        anchors.top: true
        anchors.bottom: true
        anchors.left: true
        anchors.right: true

        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "reticle-detached-islands"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: (visible && !exclusiveOverlayOpen)
            ? WlrKeyboardFocus.OnDemand
            : WlrKeyboardFocus.None

        // Full-screen mask strictly during an active drag so high-speed mouse/finger/stylus motion
        // never slips outside the card input region; immediately shrinks back to card rects on release.
        Region {
            id: fullScreenMaskRegion
            x: 0
            y: 0
            width: Math.max(1, Math.ceil(detachedOverlay.width))
            height: Math.max(1, Math.ceil(detachedOverlay.height))
        }

        mask: Region {
            id: overlayMask
            regions: detachedOverlay.anyCardDragging
                ? [fullScreenMaskRegion]
                : detachedOverlay.cardMaskRegions
        }

        function clampCardX(rawX, cardW) {
            const maxX = Math.max(safeMargin, logicalW - Math.ceil(cardW) - safeMargin);
            return Math.round(Math.max(safeMargin, Math.min(maxX, rawX)));
        }

        function clampCardY(rawY, cardH) {
            const maxY = Math.max(safeMargin, logicalH - Math.ceil(cardH) - safeMargin);
            return Math.round(Math.max(safeMargin, Math.min(maxY, rawY)));
        }

        function defaultCardX(slotIndex, cardW) {
            const centered = Math.round((logicalW - cardW) * 0.5);
            const cascade = ((slotIndex % 5) - 2) * 32;
            const offset = slotIndex === 0 ? 0 : cascade;
            return clampCardX(centered + offset, cardW);
        }

        function defaultCardY(slotIndex, cardH) {
            return clampCardY(64 + (slotIndex % 6) * 28, cardH);
        }

        function bringToFront(cardItem) {
            if (!cardItem) {
                return;
            }
            topZ += 1;
            cardItem.z = topZ;
        }

        function syncDraggingState() {
            let dragging = false;
            for (let i = 0; i < cardsRepeater.count; ++i) {
                const it = cardsRepeater.itemAt(i);
                if (it && it.isDragging) {
                    dragging = true;
                    break;
                }
            }
            if (anyCardDragging !== dragging) {
                anyCardDragging = dragging;
                scheduleMaskSync();
            }
        }

        function rebuildMaskRegions() {
            const regs = [];
            for (let i = 0; i < cardsRepeater.count; ++i) {
                const it = cardsRepeater.itemAt(i);
                if (it && it.cardMaskRegion) {
                    regs.push(it.cardMaskRegion);
                }
            }
            cardMaskRegions = regs;
            scheduleMaskSync();
        }

        function scheduleMaskSync() {
            Qt.callLater(() => overlayMask.changed());
        }

        function clampAllCards() {
            for (let i = 0; i < cardsRepeater.count; ++i) {
                const it = cardsRepeater.itemAt(i);
                if (it && it.positionInitialized && !it.isDragging) {
                    it.clampIntoBounds(false);
                }
            }
            scheduleMaskSync();
        }

        onVisibleChanged: {
            if (visible) {
                Qt.callLater(() => {
                    rebuildMaskRegions();
                    clampAllCards();
                });
            } else {
                anyCardDragging = false;
            }
        }

        onWidthChanged: {
            if (visible && width > 100) {
                clampAllCards();
            }
        }

        onHeightChanged: {
            if (visible && height > 100) {
                clampAllCards();
            }
        }

        Item {
            id: cardsLayer
            anchors.fill: parent

            Repeater {
                id: cardsRepeater
                model: ShellState.detachedIds

                onItemAdded: Qt.callLater(() => detachedOverlay.rebuildMaskRegions())
                onItemRemoved: Qt.callLater(() => {
                    detachedOverlay.syncDraggingState();
                    detachedOverlay.rebuildMaskRegions();
                })

                Item {
                    id: floatingCard

                    required property string modelData
                    required property int index

                    readonly property string islandId: modelData
                    readonly property var meta: IslandRegistry.get(islandId)
                    readonly property color accentColor: (detachedLoader.active
                        && detachedLoader.item
                        && detachedLoader.item["dynamicAccent"] !== undefined)
                        ? detachedLoader.item.dynamicAccent
                        : (islandId === "media"
                            ? MediaService.coverAccent
                            : (islandId === "weather"
                                ? WeatherService.current.accentColor
                                : IslandRegistry.accentColor(islandId)))
                    readonly property string pinnedMode: ShellState.detachedMode(islandId)

                    // Padding and pre-load mode fallbacks before LazyLoader finishes compiling
                    readonly property int padH: 24
                    readonly property int padV: 20
                    readonly property int chromeSpacing: 8
                    readonly property int fallbackIslandW: pinnedMode === "expanded" ? 256 : 196
                    readonly property int fallbackIslandH: pinnedMode === "expanded" ? 112 : 44

                    // Guard all .item reads strictly behind detachedLoader.active
                    readonly property int islandW: (detachedLoader.active && detachedLoader.item)
                        ? Math.max(160, Math.ceil(detachedLoader.item.implicitWidth))
                        : fallbackIslandW
                    readonly property int islandH: (detachedLoader.active && detachedLoader.item)
                        ? Math.max(36, Math.ceil(detachedLoader.item.implicitHeight))
                        : fallbackIslandH

                    // Loop-free integer targets derived purely from chrome + island implicit sizes
                    readonly property int targetW: Math.max(
                        184,
                        Math.max(Math.ceil(detachedChrome.implicitWidth), islandW) + padH
                    )
                    readonly property int targetH: Math.max(
                        84,
                        Math.ceil(detachedChrome.implicitHeight) + chromeSpacing + islandH + padV
                    )

                    // Plain writable coordinates (never anchored, never bound to service map)
                    property real cardX: 0
                    property real cardY: 0
                    property bool positionInitialized: false
                    property bool isDragging: false
                    property real dragStartCardX: 0
                    property real dragStartCardY: 0
                    property real dragStartSceneX: 0
                    property real dragStartSceneY: 0

                    readonly property Region cardMaskRegion: Region {
                        x: Math.floor(floatingCard.x)
                        y: Math.floor(floatingCard.y)
                        width: Math.ceil(floatingCard.width)
                        height: Math.ceil(floatingCard.height)
                    }

                    x: cardX
                    y: cardY
                    width: targetW
                    height: targetH
                    z: 10 + index

                    function clampIntoBounds(persist) {
                        const nx = detachedOverlay.clampCardX(cardX, targetW);
                        const ny = detachedOverlay.clampCardY(cardY, targetH);
                        if (cardX !== nx) {
                            cardX = nx;
                        }
                        if (cardY !== ny) {
                            cardY = ny;
                        }
                        if (persist) {
                            ShellState.setDetachedPosition(islandId, cardX, cardY);
                        }
                    }

                    Component.onCompleted: {
                        const saved = ShellState.detachedPosition(islandId);
                        if (saved) {
                            cardX = detachedOverlay.clampCardX(saved.x, targetW);
                            cardY = detachedOverlay.clampCardY(saved.y, targetH);
                        } else {
                            cardX = detachedOverlay.defaultCardX(index, targetW);
                            cardY = detachedOverlay.defaultCardY(index, targetH);
                            ShellState.setDetachedPosition(islandId, cardX, cardY);
                        }
                        positionInitialized = true;
                        detachedOverlay.scheduleMaskSync();
                    }

                    Component.onDestruction: {
                        if (isDragging) {
                            isDragging = false;
                            detachedOverlay.syncDraggingState();
                        }
                    }

                    onXChanged: detachedOverlay.scheduleMaskSync()
                    onYChanged: detachedOverlay.scheduleMaskSync()
                    onWidthChanged: {
                        if (positionInitialized && !isDragging) {
                            clampIntoBounds(false);
                        }
                        detachedOverlay.scheduleMaskSync();
                    }
                    onHeightChanged: {
                        if (positionInitialized && !isDragging) {
                            clampIntoBounds(false);
                        }
                        detachedOverlay.scheduleMaskSync();
                    }

                    LazyLoader {
                        id: detachedLoader
                        activeAsync: floatingCard.meta !== null
                        source: floatingCard.meta ? floatingCard.meta.componentUrl : ""

                        onActiveChanged: {
                            if (active && item) {
                                // Sync contract props before reparenting to avoid a 1-frame minimal flash
                                item.stage = floatingCard.pinnedMode;
                                item.detached = true;
                                item.windowRef = detachedOverlay;
                                item.parent = detachedMount;
                                item.anchors.fill = detachedMount;
                            }
                        }
                    }

                    Binding {
                        when: detachedLoader.active
                        target: detachedLoader.active ? detachedLoader.item : null
                        property: "stage"
                        value: floatingCard.pinnedMode
                    }

                    Binding {
                        when: detachedLoader.active
                        target: detachedLoader.active ? detachedLoader.item : null
                        property: "detached"
                        value: true
                    }

                    Binding {
                        when: detachedLoader.active
                        target: detachedLoader.active ? detachedLoader.item : null
                        property: "windowRef"
                        value: detachedOverlay
                    }

                    PillSurface {
                        id: detachedPill

                        anchors.fill: parent
                        targetWidth: floatingCard.targetW
                        targetHeight: floatingCard.targetH
                        targetRadius: floatingCard.islandId === "iss"
                            ? (floatingCard.pinnedMode === "expanded" ? 28 : Math.round(floatingCard.targetH * 0.5))
                            : (floatingCard.pinnedMode === "expanded" ? Theme.radiusExpanded : 20)
                        springMotion: false
                        hairlineColor: floatingCard.isDragging
                            ? Qt.rgba(1, 1, 1, 0.22)
                            : Theme.borderHairline

                        ColumnLayout {
                            id: detachedContent
                            anchors.fill: parent
                            anchors.leftMargin: floatingCard.padH / 2
                            anchors.rightMargin: floatingCard.padH / 2
                            anchors.topMargin: floatingCard.padV / 2
                            anchors.bottomMargin: floatingCard.padV / 2
                            spacing: floatingCard.chromeSpacing

                            IslandChrome {
                                id: detachedChrome
                                Layout.fillWidth: true
                                islandId: floatingCard.islandId
                                title: floatingCard.meta ? floatingCard.meta.name : floatingCard.islandId
                                icon: floatingCard.meta ? floatingCard.meta.icon : ""
                                accentColor: floatingCard.accentColor
                                detached: true
                                stage: floatingCard.pinnedMode
                                windowRef: detachedOverlay
                                opacity: (floatingCard.islandId === "iss"
                                    && !detachedChromeHover.hovered
                                    && !floatingCard.isDragging) ? 0.22 : 1.0

                                onDragStarted: (sceneX, sceneY) => {
                                    detachedOverlay.bringToFront(floatingCard);
                                    floatingCard.dragStartCardX = floatingCard.cardX;
                                    floatingCard.dragStartCardY = floatingCard.cardY;
                                    floatingCard.dragStartSceneX = sceneX;
                                    floatingCard.dragStartSceneY = sceneY;
                                    floatingCard.isDragging = true;
                                    detachedOverlay.syncDraggingState();
                                }

                                onDragMoved: (sceneX, sceneY) => {
                                    if (!floatingCard.isDragging) {
                                        return;
                                    }
                                    const dx = sceneX - floatingCard.dragStartSceneX;
                                    const dy = sceneY - floatingCard.dragStartSceneY;
                                    floatingCard.cardX = detachedOverlay.clampCardX(
                                        floatingCard.dragStartCardX + dx,
                                        floatingCard.targetW
                                    );
                                    floatingCard.cardY = detachedOverlay.clampCardY(
                                        floatingCard.dragStartCardY + dy,
                                        floatingCard.targetH
                                    );
                                }

                                onDragEnded: {
                                    if (!floatingCard.isDragging) {
                                        return;
                                    }
                                    floatingCard.isDragging = false;
                                    detachedOverlay.syncDraggingState();
                                    floatingCard.clampIntoBounds(true);
                                    detachedOverlay.scheduleMaskSync();
                                }

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: Theme.scaledDuration(180)
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                HoverHandler {
                                    id: detachedChromeHover
                                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
                                    acceptedPointerTypes: PointerDevice.Generic | PointerDevice.Finger | PointerDevice.Cursor | PointerDevice.Pen
                                }
                            }

                            Item {
                                id: detachedMount
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                implicitWidth: floatingCard.islandW
                                implicitHeight: floatingCard.islandH

                                Text {
                                    anchors.centerIn: parent
                                    visible: !detachedLoader.active
                                    text: "Loading..."
                                    color: Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontXs
                                    textFormat: Text.PlainText
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
