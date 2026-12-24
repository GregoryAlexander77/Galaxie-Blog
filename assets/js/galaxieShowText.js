/*	See it, in the Wording editor (Languages window, 5.35): highlights one phrase on the page. Only a page asked for with ?showText=key by
	someone who may change the wording has this script (Application.cfc showTextRequest); readers never load it.

	The page has the phrase between two characters that can't be seen (models/Galaxie.cfc markText). This takes them out, wraps the text
	in between, and scrolls to it. A phrase in an attribute (a placeholder, a title, a picture's alt) can't be wrapped, so the element that has it
	is highlighted. Windows and comments that load later are read as they arrive, and the windows the page opens are asked for the phrase too. */
(function () {
	"use strict";
	var START = "\u2063", END = "\u2064", BOTH = /[\u2063\u2064]/g;
	var me = document.currentScript, key = me ? me.getAttribute("data-key") : "", phrase = me ? me.getAttribute("data-phrase") || "" : "";
	var attributes = ["placeholder", "title", "alt", "aria-label", "value", "label", "data-title", "content", "validationmessage", "data-required-msg", "data-email-msg", "data-msg"];
	var found = [], messages = [], inTitle = false, inHead = false, shown = null, panel = null, busy = false;

	function has(text) { return typeof text === "string" && (text.indexOf(START) >= 0 || text.indexOf(END) >= 0); }
	function clean(text) { return text.replace(BOTH, ""); }
	function skipped(el) { return !el || /^(SCRIPT|STYLE|NOSCRIPT|TEMPLATE)$/.test(el.nodeName); }
	function add(el) { if (el && found.indexOf(el) < 0) { found.push(el); } }

	function mark(el) {
		// An option has no box of its own: its list is highlighted. A hidden box stands for the one Kendo drew beside it.
		if (/^(OPTION|OPTGROUP)$/.test(el.nodeName)) { el = el.closest("select") || el; }
		if (el.nodeName === "META" || el.nodeName === "LINK") { inHead = true; return; }
		el.classList.add("galaxieShowTextHost");
		add(el);
	}

	function wrap(node, from, to) {
		var span = document.createElement("span"), part = node.splitText(from);
		part.splitText(to - from);
		span.className = "galaxieShowText";
		part.parentNode.insertBefore(span, part);
		span.appendChild(part);
		add(span);
	}

	// The text between a START and its END, which may be in another element: "Read our {link}" has a link in the middle.
	function readText(root) {
		var walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT, null), nodes = [], node, open = false, end = null;
		while ((node = walker.nextNode())) { nodes.push(node); }
		nodes.forEach(function (one, n) {
			var parent = one.parentNode, text = one.nodeValue, ranges = [], out = "", from = -1, i, c;
			if (skipped(parent) || (!open && !has(text))) { return; }
			if (open && end && nodes.indexOf(end) < n) { open = false; if (!has(text)) { return; } }
			from = open ? 0 : -1;
			for (i = 0; i < text.length; i++) {
				c = text.charAt(i);
				if (c === START) {
					from = out.length;
					// Without its end further on, only this piece of text is the phrase.
					end = null;
					nodes.slice(n).some(function (later) { if (later.nodeValue.indexOf(END, later === one ? i : 0) >= 0) { end = later; return true; } return false; });
					open = !!end;
				} else if (c === END) {
					if (from >= 0) { ranges.push([from, out.length]); }
					from = -1;
					open = false;
				} else {
					out += c;
				}
			}
			if (from >= 0) { ranges.push([from, out.length]); }
			if (out !== text) { one.nodeValue = out; }
			if (/^(TITLE)$/.test(parent.nodeName)) { inTitle = inTitle || ranges.length > 0; return; }
			if (/^(OPTION|TEXTAREA)$/.test(parent.nodeName)) { if (ranges.length) { mark(parent); } return; }
			ranges.reverse().forEach(function (r) { if (out.substring(r[0], r[1]).trim()) { wrap(one, r[0], r[1]); } });
		});
	}

	function readAttributes(root) {
		var all = root.nodeType === 1 ? [root] : [];
		if (root.querySelectorAll) { all = all.concat(Array.prototype.slice.call(root.querySelectorAll("*"))); }
		all.forEach(function (el) {
			var i, value;
			if (skipped(el)) { return; }
			for (i = 0; i < el.attributes.length; i++) {
				value = el.attributes[i].value;
				if (has(value)) {
					el.setAttribute(el.attributes[i].name, clean(value));
					// What a form says about a box that isn't filled in right: the box itself has it.
					if (/^validationmessage$|-msg$/.test(el.attributes[i].name)) { messages.push(el); }
					mark(el);
				}
			}
			if (/^(INPUT|TEXTAREA)$/.test(el.nodeName) && el.type !== "file" && has(el.value)) { el.value = clean(el.value); mark(el); }
		});
	}

	function read(root) {
		if (root.nodeType === 3) { root = root.parentNode; }
		if (!root || !root.isConnected || (root.nodeType === 1 && root.closest("#galaxieShowTextPanel"))) { return; }
		busy = true;
		readText(root);
		readAttributes(root);
		if (has(document.title)) { document.title = clean(document.title); inTitle = true; }
		busy = false;
	}

	// The phrase in an answer of the api, such as a label of the shop: only where it is all of a text.
	function markAnswer(value) {
		var name;
		if (typeof value === "string") { return value === phrase ? START + value + END : value; }
		if (value && typeof value === "object") { for (name in value) { if (Object.prototype.hasOwnProperty.call(value, name)) { value[name] = markAnswer(value[name]); } } }
		return value;
	}

	function visible(el) {
		var box;
		if (!el.isConnected) { return false; }
		box = el.getBoundingClientRect();
		return box.width > 0 && box.height > 0 && getComputedStyle(el).visibility !== "hidden";
	}

	function show() {
		var seen, text;
		// Kendo moves and redraws what it makes widgets of: only what is still on the page counts.
		found = found.filter(function (el) { return el.isConnected; });
		seen = found.filter(visible);
		// A window that opened over the page comes first: the phrase in it is what the link was for.
		seen.sort(function (a, b) { return (b.closest(".k-window") ? 1 : 0) - (a.closest(".k-window") ? 1 : 0); });
		if (seen.length && (!shown || !visible(shown) || (seen[0].closest(".k-window") && !shown.closest(".k-window")))) {
			shown = seen[0];
			shown.scrollIntoView({ block: "center" });
			shown.classList.add("galaxieShowTextNow");
		}
		if (seen.length) {
			text = messages.indexOf(shown) >= 0 ? "The highlighted box shows the phrase when it's left empty or isn't filled in right."
				: seen.length === 1 ? "The phrase is highlighted." : "The phrase is highlighted in " + seen.length + " places.";
		} else if (found.length) {
			text = "The phrase is on this page, but hidden for now. It's highlighted when what it's in opens, such as a menu or the comments.";
		} else if (inTitle) {
			text = "The phrase is in this page's title: the browser's tab shows it.";
		} else if (inHead) {
			text = "The phrase is in this page's description, for search engines and shared links. Readers don't see it on the page.";
		} else {
			text = "The phrase isn't on this page right now. Some phrases show only at times, such as after a form is sent, or not at all where you have put your own menu or text.";
		}
		draw(text);
	}

	function draw(text) {
		var close;
		if (!document.body) { return; }
		if (!panel) {
			panel = document.createElement("div");
			panel.id = "galaxieShowTextPanel";
			panel.setAttribute("role", "status");
			panel.dir = "ltr";
			panel.lang = "en";
			panel.appendChild(document.createElement("span"));
			panel.appendChild(document.createElement("code")).textContent = key;
			close = panel.appendChild(document.createElement("button"));
			close.type = "button";
			close.textContent = "Close";
			close.addEventListener("click", function () { panel.hidden = true; });
			document.body.appendChild(panel);
		}
		if (panel.firstChild.textContent !== text) { panel.firstChild.textContent = text; }
	}

	function start() {
		var style = document.createElement("style"), timer = 0, waiting = [];
		style.textContent = ".galaxieShowText{background:#ffe16b!important;color:#1b1b1b!important;box-shadow:0 0 0 3px #ffe16b;border-radius:2px}"
			+ ".galaxieShowTextHost{outline:3px solid #e0a800!important;outline-offset:2px;box-shadow:0 0 0 6px rgba(255,225,107,.6)!important}"
			+ "@media (prefers-reduced-motion:no-preference){.galaxieShowTextNow{animation:galaxieShowTextNow .5s ease-in-out 4 alternate}}@keyframes galaxieShowTextNow{to{box-shadow:0 0 0 9px rgba(224,168,0,.75)}}"
			+ "#galaxieShowTextPanel{position:fixed;left:16px;bottom:16px;z-index:2147483000;max-width:min(440px,calc(100vw - 32px));box-sizing:border-box;padding:12px 14px;border-radius:8px;background:#1b1b1b;color:#fff;font:14px/1.45 system-ui,sans-serif;box-shadow:0 4px 18px rgba(0,0,0,.35)}"
			+ "#galaxieShowTextPanel[hidden]{display:none}#galaxieShowTextPanel code{display:block;margin:4px 0 8px;font-size:12px;color:#cfcfcf;background:none;padding:0;word-break:break-all}"
			+ "#galaxieShowTextPanel button{font:inherit;color:#1b1b1b;background:#fff;border:0;border-radius:5px;padding:4px 12px;cursor:pointer}";
		document.head.appendChild(style);
		// The windows the page opens (search, contact, subscribe) are pages of their own: they mark the phrase too. Not a component (.cfc),
		// which Adobe ColdFusion refuses an argument it doesn't have.
		if (window.jQuery) {
			window.jQuery.ajaxPrefilter(function (options) {
				var url = options.url, at, filter = options.dataFilter;
				if (phrase && typeof url === "string" && /\/api\/\w+\.cfc\?/i.test(url)) {
					options.dataFilter = function (data, type) {
						data = filter ? filter.call(this, data, type) : data;
						if (typeof data !== "string" || data.indexOf(phrase.charAt(0)) < 0) { return data; }
						try { return JSON.stringify(markAnswer(JSON.parse(data))); } catch (notJson) { return data; }
					};
				}
				if (typeof url !== "string" || !/^get$/i.test(options.type || "get") || !/\.cfm(\?|#|$)/i.test(url) || /[?&]showText=/.test(url)
					|| !(url.charAt(0) === "/" && url.charAt(1) !== "/" || url.indexOf(location.origin + "/") === 0)) { return; }
				at = url.indexOf("#");
				options.url = (at < 0 ? url : url.substring(0, at)) + (url.indexOf("?") < 0 ? "?" : "&") + "showText=" + encodeURIComponent(key) + (at < 0 ? "" : url.substring(at));
			});
		}
		read(document.documentElement);
		new MutationObserver(function (changes) {
			if (busy) { return; }
			changes.forEach(function (change) {
				if (change.type === "childList") { Array.prototype.push.apply(waiting, change.addedNodes); } else { waiting.push(change.target); }
			});
			if (!timer) {
				timer = setTimeout(function () {
					var list = waiting;
					timer = 0;
					waiting = [];
					list.forEach(function (node) { if (has(node.nodeType === 1 ? node.outerHTML : node.nodeValue) || (node.nodeType === 1 && has(node.value))) { read(node); } });
					show();
				}, 60);
			}
		}).observe(document.documentElement, { childList: true, subtree: true, characterData: true, attributes: true, attributeFilter: attributes });
		// Once the page has settled: pictures and Kendo change its height.
		setTimeout(show, document.readyState === "complete" ? 100 : 700);
		window.addEventListener("load", function () { shown = null; setTimeout(show, 900); });
		// Opening a menu or the comments changes styles only.
		document.addEventListener("click", function () { setTimeout(show, 500); });
	}

	if (document.readyState === "loading") { document.addEventListener("DOMContentLoaded", start); } else { start(); }
}());
