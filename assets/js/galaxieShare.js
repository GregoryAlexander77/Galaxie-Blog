/*
	Share buttons (2026-11-23): the ones that work in the browser. The rest are plain links (models/services/Sharing.cfc,
	includes/templates/content/shareButtons.cfm). No outside script and nothing sent anywhere until the reader clicks.

	- Copy link: copies the post's address.
	- Instagram: Instagram has no share page for a link. On a phone the phone's own share sheet opens (Instagram is in it); on a
	  computer the link is copied, with a word on how to use it.
	- Mastodon: every Mastodon server is its own site, so the reader types theirs once; it is remembered in their browser.
	- More: the phone's (or computer's) own share sheet, where the browser has one.
*/
(function () {
	"use strict";

	function said(box, text) {
		var line = box.querySelector(".galaxieShareSaid");
		if (!line) { return; }
		line.textContent = text;
		clearTimeout(line._galaxieTimer);
		line._galaxieTimer = setTimeout(function () { line.textContent = ""; }, 6000);
	}

	function copy(box, text, message) {
		function done() { said(box, message); }
		if (navigator.clipboard && window.isSecureContext) {
			navigator.clipboard.writeText(text).then(done, function () { fallbackCopy(text); done(); });
		} else {
			fallbackCopy(text);
			done();
		}
	}

	function fallbackCopy(text) {
		var area = document.createElement("textarea");
		area.value = text;
		area.setAttribute("readonly", "");
		area.style.position = "fixed";
		area.style.opacity = "0";
		document.body.appendChild(area);
		area.select();
		try { document.execCommand("copy"); } catch (e) {}
		document.body.removeChild(area);
	}

	// The page's words (window.galaxieT, lang/<code>/public.json), with the English kept here for a page without them.
	function tx(key, values, english) { return window.galaxieT && window.galaxieText && window.galaxieText[key] != null ? window.galaxieT(key, values) : english; }

	function canShareNatively(url) {
		try { return !!(navigator.share && (!navigator.canShare || navigator.canShare({ url: url }))); } catch (e) { return false; }
	}

	function nativeShare(box, url, title) {
		return navigator.share({ title: title, url: url }).catch(function () {});
	}

	function savedServer() {
		try { return localStorage.getItem("galaxieMastodonServer") || ""; } catch (e) { return ""; }
	}

	function cleanServer(value) {
		var server = String(value || "").trim().replace(/^https?:\/\//i, "").replace(/\/.*$/, "").replace(/^@?[^@]*@/, "").toLowerCase();
		return /^[a-z0-9.-]+\.[a-z]{2,}$/.test(server) ? server : "";
	}

	function openMastodon(box, url, title) {
		var input = box.querySelector(".galaxieShareServer");
		var server = cleanServer(input ? input.value : "");
		if (!server) { said(box, tx("js.typeMastodon", {}, "Type your Mastodon server, like mastodon.social.")); if (input) { input.focus(); } return; }
		try { localStorage.setItem("galaxieMastodonServer", server); } catch (e) {}
		window.open("https://" + server + "/share?text=" + encodeURIComponent(title + " " + url), "_blank", "noopener");
	}

	function setUp(box) {
		var url = box.getAttribute("data-url");
		var title = box.getAttribute("data-title");
		var mastodon = box.querySelector(".galaxieShareMastodon");
		if (canShareNatively(url)) { box.classList.add("canShareNatively"); }

		box.addEventListener("click", function (e) {
			var button = e.target.closest("button[data-share]");
			if (!button || !box.contains(button)) { return; }
			var kind = button.getAttribute("data-share");
			if (kind === "copy") {
				copy(box, url, tx("js.linkCopied", {}, "The link is copied."));
			} else if (kind === "native") {
				nativeShare(box, url, title);
			} else if (kind === "instagram") {
				if (canShareNatively(url) && /Android|iPhone|iPad|iPod/i.test(navigator.userAgent)) {
					nativeShare(box, url, title);
				} else {
					copy(box, url, tx("js.instagramCopied", {}, "Instagram can't take a link from a web page, so the link is copied. Paste it in a story's link sticker or your bio."));
				}
			} else if (kind === "mastodon") {
				var open = !mastodon.classList.contains("open");
				mastodon.classList.toggle("open", open);
				if (open) {
					var input = mastodon.querySelector(".galaxieShareServer");
					if (input && !input.value) { input.value = savedServer(); }
					if (input) { input.focus(); }
				}
			}
		});
		var go = box.querySelector(".galaxieShareMastodonGo");
		if (go) { go.addEventListener("click", function () { openMastodon(box, url, title); }); }
		var server = box.querySelector(".galaxieShareServer");
		if (server) { server.addEventListener("keydown", function (e) { if (e.key === "Enter") { e.preventDefault(); openMastodon(box, url, title); } }); }
	}

	function start() {
		var boxes = document.querySelectorAll(".galaxieShare:not([data-share-ready])");
		for (var i = 0; i < boxes.length; i++) {
			boxes[i].setAttribute("data-share-ready", "1");
			setUp(boxes[i]);
		}
	}

	if (document.readyState === "loading") { document.addEventListener("DOMContentLoaded", start); } else { start(); }
})();
