<!--- A plugin's settings while the plugin is off (2026-12-13, owner): they show, but locked, and a click or a key in them says to turn
the plugin on first. Used by Integrations (window 133) and a plugin's own settings page (window 135). galaxiePluginOffLock(rows, title)
locks the rows (a jQuery set: table rows or a div); the notice with the Turn on button is the caller's. --->
<style>
	.plOffLocked { opacity: .55; cursor: not-allowed }
	.plOffLocked input, .plOffLocked textarea, .plOffLocked select, .plOffLocked button, .plOffLocked label,
	.plOffLocked .k-button, .plOffLocked .k-widget, .plOffLocked .k-switch { pointer-events: none }
	.plOffNotice { border-left: 4px solid #f0ad4e !important; border-radius: 4px }
	.plOffNotice .plOffButtons { margin-top: .6em; display: flex; flex-wrap: wrap; gap: 8px }
	.plOffNotice.plOffFlash { animation: plOffFlash 1s ease-out }
	@keyframes plOffFlash { from { background-color: rgba(240, 173, 78, .45) } to { background-color: transparent } }
</style>
<script>
window.galaxiePluginOffLock = function (rows, title) {
	if (!rows || !rows.length) { return; }
	rows.addClass("plOffLocked").attr("title", "Turn on " + title + " first");
	function lockAll() {
		rows.find("input, textarea, select, button").prop("disabled", true).attr("tabindex", "-1");
		rows.find("[data-role]").each(function () {
			var w = window.kendo ? kendo.widgetInstance($(this)) : null;
			if (w && typeof w.enable === "function") { try { w.enable(false); } catch (e) {} }
		});
	}
	// The plugin's own script may set its fields up a little later, so they are locked again then.
	lockAll(); setTimeout(lockAll, 400); setTimeout(lockAll, 1500);
	var last = 0;
	function warn(e) {
		// Links to help pages still work.
		if (e && $(e.target).closest("a[href]:not(.k-button)").length) { return; }
		if (e) { e.preventDefault(); e.stopPropagation(); }
		if (e && e.type === "focusin" && e.target && e.target.blur) { e.target.blur(); }
		var now = Date.now();
		if (now - last < 2000) { return; }
		last = now;
		galaxieNotify("Turn it on first", title + " is off. Turn it on before changing its settings.", "warning", { seconds: 6 });
		var notice = rows.closest(".k-window-content").find(".plOffNotice").first();
		if (notice.length) { notice.removeClass("plOffFlash"); void notice[0].offsetWidth; notice.addClass("plOffFlash"); }
	}
	rows.on("mousedown click keydown focusin paste", warn);
};
</script>
