pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

/*
 * MediaState.qml
 *
 * The one place that decides "which player is the active one" and forwards
 * transport commands to it. The bar pill, the quick panel's now-playing card
 * and the XF86 media-key IPC all call these functions, so a laptop key and a
 * click on the pill can never target different players.
 *
 * Selection rule: prefer a player that is actually playing; otherwise the
 * first player that has a title. Transport calls are gated on the player's
 * can* capabilities so media keys never spam D-Bus errors for a player
 * that cannot perform the action.
 */
Singleton {
    id: root

    function activePlayer() {
        var players = Mpris.players.values;
        var playing = null;
        var fallback = null;
        for (var i = 0; i < players.length; i++) {
            var p = players[i];
            if (p.isPlaying && (!playing || (p.trackTitle || "") !== "")) playing = p;
            if (!fallback && p.trackTitle) fallback = p;
        }
        return playing || fallback || (players.length > 0 ? players[0] : null);
    }

    function togglePlaying() {
        var p = root.activePlayer();
        if (p && p.canTogglePlaying) p.togglePlaying();
    }

    function next() {
        var p = root.activePlayer();
        if (p && p.canGoNext) p.next();
    }

    function previous() {
        var p = root.activePlayer();
        if (p && p.canGoPrevious) p.previous();
    }
}