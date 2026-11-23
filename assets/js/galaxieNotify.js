/*
	Notifications (2026-11-16, owner): a message box that slides in at the top right and stacks downward, like the ones on
	gregoryalexander.com's home page. Loaded for signed-in administrators only for now (includes/templates/tailEndScripts.cfm).

	galaxieNotify(title, message, type, options)
		type: "info" or "success" (the normal look), "warning" or "error" (the problem look). Title and message are plain text.
		Normal ones go away after 8 seconds; warnings and errors stay until they're clicked, unless options.seconds says how long.
		Any of them closes on a click.

	The look (owner, 11-16, after comparing the Kendo themes on Docker; colors 11-19):
	- The owner's GA shape: rounded corners, a line under the title.
	- Normal (info, success): one blue with white text on every theme (owner 11-19). It was the theme's primary color, but on an
	  orange theme that came out close to the error red, and red is only for errors.
	- Warnings: the black theme's yellow with dark text; errors: the black theme's red with white text, on every theme, so a problem
	  looks the same everywhere.
	- On a dark page, every box gets a thin light outline and a deeper shadow, so it lifts off the page.
	The colors are measured in the browser, so they follow whatever theme the page uses, including ones added later.
*/
(function (window, $) {
	"use strict";
	var settings = { baseUrl: "", normalSeconds: 8 };
	var colors = null, widget = null, loading = null;

	var NORMAL = { box: [0, 102, 204], text: [255, 255, 255] }; // Kendo Default's info blue (#06c).
	var PROBLEM = {
		warning: { box: [255, 180, 0], text: [33, 33, 33] },
		error: { box: [206, 62, 60], text: [255, 255, 255] }
	};

	function parse(c) { return (String(c).match(/[\d.]+/g) || [255, 255, 255]).slice(0, 3).map(Number); }
	function lum(rgb) {
		var a = rgb.map(function (v) { v /= 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); });
		return 0.2126 * a[0] + 0.7152 * a[1] + 0.0722 * a[2];
	}
	function contrast(a, b) { var l1 = lum(a), l2 = lum(b); return (Math.max(l1, l2) + 0.05) / (Math.min(l1, l2) + 0.05); }
	function mix(rgb, toward, amount) { return rgb.map(function (v, i) { return v + (toward[i] - v) * amount; }); }
	function css(rgb) { return "rgb(" + rgb.map(Math.round).join(",") + ")"; }

	// The page color, measured once, for the shadow on a dark page.
	function measure() {
		var pageColor = window.getComputedStyle($(".k-content").first()[0] || document.body).backgroundColor;
		var page = /rgba\(0, 0, 0, 0\)|transparent/.test(pageColor) ? [255, 255, 255] : parse(pageColor);
		var darkPage = lum(page) < 0.2;
		return {
			normal: NORMAL,
			shadow: darkPage ? "0 0 0 1px rgba(255,255,255,.35), 0 6px 18px rgba(0,0,0,.6)" : "0 4px 14px rgba(0,0,0,.18)"
		};
	}

	function styles() {
		var rule = function (cls, c) { return ".galaxieNote." + cls + " { background: " + css(c.box) + "; color: " + css(c.text) + "; }"; };
		$("<style id=\"galaxieNotifyStyles\"></style>").text(
			"#galaxieNotifyArea { position: fixed; top: 20px; right: 20px; z-index: 30000; width: 320px; max-width: calc(100% - 40px); display: flex; flex-direction: column; gap: 10px; pointer-events: none; }" +
			"#galaxieNotifyArea .k-notification { background: transparent; border: 0; padding: 0; margin: 0; pointer-events: auto; cursor: pointer; }" +
			// A long word with no spaces (a file path, an address) breaks onto the next line instead of running off the box (owner, 11-17).
			".galaxieNote { border-radius: 10px; font-size: 10pt; white-space: normal; text-align: left; box-shadow: " + colors.shadow + "; overflow-wrap: anywhere; word-break: break-word; max-width: 100%; box-sizing: border-box; }" +
			".galaxieNote h3 { font-size: 1em; font-weight: bold; margin: 0; padding: 10px 12px 6px; border-bottom: 1px solid currentColor; color: inherit; }" +
			".galaxieNote p { margin: 0; padding: 8px 12px 12px; line-height: 1.5; color: inherit; }" +
			rule("galaxieNoteNormal", colors.normal) + rule("galaxieNoteWarning", PROBLEM.warning) + rule("galaxieNoteError", PROBLEM.error) +
			"@media (max-width: 600px) { #galaxieNotifyArea { top: 10px; right: 10px; left: 10px; width: auto; max-width: none; } }"
		).appendTo("head");
	}

	// Kendo's notification widget: part of Kendo Professional, a separate file in the embedded Kendo Core.
	function ready() {
		if (widget) { return $.Deferred().resolve().promise(); }
		if (loading) { return loading; }
		var load = window.kendo && kendo.ui && kendo.ui.Notification ? $.Deferred().resolve().promise()
			: $.ajax({ url: settings.baseUrl + "/assets/libs/kendoCore/js/kendo.notification.min.js", dataType: "script", cache: true });
		loading = load.then(function () {
			colors = measure();
			styles();
			var area = $('<div id="galaxieNotifyArea" role="status" aria-live="polite"></div>').appendTo("body");
			widget = $("<span></span>").appendTo("body").kendoNotification({
				appendTo: area,
				autoHideAfter: 0,
				hideOnClick: true,
				stacking: "down",
				button: false,
				templates: [{ type: "galaxie", template: '<div class="galaxieNote #: cls #"><h3>#: title #</h3><p>#: message #</p></div>' }]
			}).data("kendoNotification");
		});
		return loading;
	}

	function notify(title, message, type, options) {
		type = String(type || "info").toLowerCase();
		options = options || {};
		var problem = type === "warning" || type === "error";
		// options.seconds: how long it stays (the error notices fade after 15, owner 11-16). Without it, a problem stays until clicked.
		var seconds = options.seconds ? Number(options.seconds) : (problem ? 0 : settings.normalSeconds);
		var cls = type === "warning" ? "galaxieNoteWarning" : (type === "error" ? "galaxieNoteError" : "galaxieNoteNormal");
		return ready().then(function () {
			// A problem stays until it's clicked; a normal one goes after a few seconds.
			widget.one("show", function (e) {
				var shown = $(e.element);
				if (seconds > 0) {
					setTimeout(function () { shown.fadeOut(300, function () { shown.remove(); }); }, seconds * 1000);
				}
			});
			widget.show({ title: String(title || ""), message: String(message || ""), cls: cls }, "galaxie");
		});
	}

	window.galaxieNotify = notify;
	window.galaxieNotify.init = function (options) { $.extend(settings, options || {}); };
})(window, jQuery);
