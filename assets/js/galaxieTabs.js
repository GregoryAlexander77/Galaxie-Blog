/*
	Galaxie Tabs (2026-11-19, owner): tabs in a post or page, for example the same code in CFScript and in tags, or alternate content.

	What's saved in the post is plain HTML that reads fine without this script (in the RSS/Atom feed, a subscriber email, cfblogs,
	search engines): each tab one after the other under its own title.

		<div class="galaxieTabs" data-group="cfml">
			<div class="galaxieTab"><p class="galaxieTabTitle"><strong>Script</strong></p> ...anything... </div>
			<div class="galaxieTab"><p class="galaxieTabTitle"><strong>Tags</strong></p> ...anything... </div>
		</div>

	This script turns each one into a tab row with the markup of Kendo's TabStrip (k-tabstrip, k-tabstrip-items, k-item,
	k-state-active, k-content), so every theme's own tab styling applies, without loading Kendo's TabStrip script.

	data-group (optional): tab sets with the same group switch together. Pick "Tags" on one CFML example and every CFML example on
	the page shows Tags, and the choice is remembered in this browser for the next page.

	Loaded only on pages that have tabs: galaxieLoader.tabs in head.cfm, called from tailEndScripts.cfm. Also used by the TinyMCE
	"Insert tabs" button (tinyMce.cfm), which writes the same markup.
*/
(function (window, document) {
	"use strict";

	var STORE_PREFIX = "galaxieTabs:";
	var counter = 0;

	function remembered(group) {
		if (!group) { return ""; }
		try { return window.localStorage.getItem(STORE_PREFIX + group) || ""; } catch (e) { return ""; }
	}

	function remember(group, title) {
		if (!group) { return; }
		try { window.localStorage.setItem(STORE_PREFIX + group, title); } catch (e) { /* Private window or storage off: just not remembered. */ }
	}

	function titleOf(tab, index) {
		var titleElement = tab.querySelector(":scope > .galaxieTabTitle");
		var text = titleElement ? (titleElement.textContent || "").replace(/\s+/g, " ").trim() : "";
		return text || tab.getAttribute("data-title") || (window.galaxieT ? window.galaxieT("js.tabNumber", { number: index + 1 }) : "Tab " + (index + 1));
	}

	// Shows one tab of a set. Code with line numbers needs a resize when it becomes visible: Prism measures the lines.
	function select(set, index, focus) {
		var items = set.galaxieTabItems;
		var panels = set.galaxieTabPanels;
		for (var i = 0; i < items.length; i++) {
			var on = i === index;
			items[i].classList.toggle("k-state-active", on);
			items[i].classList.toggle("k-tab-on-top", on);
			items[i].classList.toggle("k-state-default", !on);
			items[i].setAttribute("aria-selected", on ? "true" : "false");
			items[i].setAttribute("tabindex", on ? "0" : "-1");
			panels[i].classList.toggle("k-state-active", on);
			panels[i].hidden = !on;
		}
		set.galaxieTabIndex = index;
		if (focus) { items[index].focus(); }
		try { window.dispatchEvent(new Event("resize")); } catch (e) { /* Very old browsers: line numbers may be off until the next resize. */ }
	}

	// Every set in the same group shows the tab with the same title, when it has one.
	function selectInGroup(group, title, except) {
		var sets = document.querySelectorAll('.galaxieTabs[data-group="' + group.replace(/"/g, '\\"') + '"].galaxieTabsReady');
		for (var i = 0; i < sets.length; i++) {
			if (sets[i] === except) { continue; }
			var titles = sets[i].galaxieTabTitles;
			var at = titles.indexOf(title);
			if (at >= 0 && at !== sets[i].galaxieTabIndex) { select(sets[i], at, false); }
		}
	}

	function choose(set, index, focus) {
		select(set, index, focus);
		var group = set.getAttribute("data-group");
		if (group) {
			var title = set.galaxieTabTitles[index];
			remember(group, title);
			selectInGroup(group, title, set);
		}
	}

	function onKey(event) {
		var item = event.target.closest(".k-item");
		if (!item) { return; }
		var set = item.closest(".galaxieTabs");
		var count = set.galaxieTabItems.length;
		var index = set.galaxieTabIndex;
		var next = -1;
		switch (event.key) {
			case "ArrowRight": case "ArrowDown": next = (index + 1) % count; break;
			case "ArrowLeft": case "ArrowUp": next = (index - 1 + count) % count; break;
			case "Home": next = 0; break;
			case "End": next = count - 1; break;
			default: return;
		}
		event.preventDefault();
		choose(set, next, true);
	}

	function build(set) {
		if (set.classList.contains("galaxieTabsReady")) { return; }
		var tabs = [];
		for (var c = 0; c < set.children.length; c++) {
			if (set.children[c].classList.contains("galaxieTab")) { tabs.push(set.children[c]); }
		}
		if (!tabs.length) { return; }

		var id = "galaxieTabs" + (++counter);
		var list = document.createElement("ul");
		list.className = "k-reset k-tabstrip-items galaxieTabsList";
		list.setAttribute("role", "tablist");

		set.galaxieTabItems = [];
		set.galaxieTabPanels = [];
		set.galaxieTabTitles = [];

		tabs.forEach(function (tab, i) {
			var title = titleOf(tab, i);
			var item = document.createElement("li");
			item.className = "k-item k-state-default" + (i === 0 ? " k-first" : "") + (i === tabs.length - 1 ? " k-last" : "");
			item.id = id + "-tab" + i;
			item.setAttribute("role", "tab");
			item.setAttribute("aria-controls", id + "-panel" + i);
			var link = document.createElement("span");
			link.className = "k-link";
			link.textContent = title;
			item.appendChild(link);
			item.addEventListener("click", function () { choose(set, i, false); });
			list.appendChild(item);

			tab.classList.add("k-content");
			tab.id = id + "-panel" + i;
			tab.setAttribute("role", "tabpanel");
			tab.setAttribute("aria-labelledby", item.id);
			tab.setAttribute("tabindex", "0");

			set.galaxieTabItems.push(item);
			set.galaxieTabPanels.push(tab);
			set.galaxieTabTitles.push(title);
		});

		list.addEventListener("keydown", onKey);
		set.insertBefore(list, set.firstChild);
		set.classList.add("k-widget", "k-tabstrip", "k-tabstrip-top", "galaxieTabsReady");

		var start = 0;
		var saved = remembered(set.getAttribute("data-group"));
		if (saved && set.galaxieTabTitles.indexOf(saved) >= 0) { start = set.galaxieTabTitles.indexOf(saved); }
		select(set, start, false);
	}

	// Builds every tab set inside root (the whole page when not given). Safe to call again after content is added.
	function init(root) {
		var sets = (root || document).querySelectorAll(".galaxieTabs:not(.galaxieTabsReady)");
		for (var i = 0; i < sets.length; i++) { build(sets[i]); }
	}

	window.galaxieTabs = { init: init };
})(window, document);
