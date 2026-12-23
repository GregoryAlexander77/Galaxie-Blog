/*
	The readers' list of documents (2026-12-17): on the Documents page (documents/index.cfm) and wherever a post or a page has the
	Documents block, <div class="galaxieDocuments" data-documents="* or a folder's id">. Loaded only where there is one
	(includes/templates/tailEndScripts.cfm). No library needed.

	The server (api/Documents.cfc readerList) sends only what this visitor may open. Nothing here decides who sees what, and the
	block in the post names nothing, so a stored or shared copy of the page gives nothing away. A file comes from documents/get.cfm,
	which checks again.
*/
var galaxieDocuments = (function () {
	"use strict";
	var base = "", onPage = false, waiting = {};

	var css = ".galaxieDocuments .gdTop{display:flex;flex-wrap:wrap;gap:8px;align-items:center;margin:0 0 12px}"
		+ ".galaxieDocuments .gdSearch{flex:1 1 220px;max-width:420px;min-width:0;padding:8px 10px;font:inherit;color:inherit;background:transparent;border:1px solid rgba(128,128,128,.6);border-radius:5px;box-sizing:border-box}"
		+ ".galaxieDocuments details{border:1px solid rgba(128,128,128,.35);border-radius:6px;margin:0 0 10px;overflow:hidden}"
		+ ".galaxieDocuments summary{cursor:pointer;padding:9px 12px;font-weight:600;background:rgba(128,128,128,.12)}"
		+ ".galaxieDocuments summary small{font-weight:400;opacity:.75;margin-left:6px}"
		+ ".galaxieDocuments .gdList{list-style:none;margin:0;padding:0}"
		+ ".galaxieDocuments .gdList li{display:flex;gap:10px;align-items:flex-start;margin:0;padding:9px 12px;border-top:1px solid rgba(128,128,128,.22);list-style:none}"
		+ ".galaxieDocuments .gdList li:nth-child(even){background:rgba(128,128,128,.06)}"
		+ ".galaxieDocuments .gdExt{flex:0 0 46px;box-sizing:border-box;margin-top:3px;padding:2px 3px;border-radius:3px;background:#5f676e;color:#fff;font-size:11px;line-height:1.4;font-weight:600;text-align:center}"
		+ ".galaxieDocuments .gdExt.pdf{background:#b3261e}.galaxieDocuments .gdExt.word{background:#1d5fa8}.galaxieDocuments .gdExt.sheet{background:#1f7a45}.galaxieDocuments .gdExt.slides{background:#b3541e}"
		+ ".galaxieDocuments .gdWhat{flex:1 1 auto;min-width:0;overflow-wrap:anywhere}"
		+ ".galaxieDocuments .gdWhat p{margin:2px 0 0;font-size:.92em}"
		+ ".galaxieDocuments .gdWhat small{opacity:.75}"
		+ ".galaxieDocuments .gdNote{margin:0 0 12px}";

	function el(tag, className, text) {
		var e = document.createElement(tag);
		if (className) { e.className = className; }
		if (text !== undefined) { e.textContent = text; }
		return e;
	}
	// The page's words (window.galaxieT, lang/<code>/public.json), with the English kept here for a page without them. A text that
	// depends on a count is { one, other }.
	function tx(key, values, english) {
		values = values || {};
		if (window.galaxieT && window.galaxieText && window.galaxieText[key] != null) { return window.galaxieT(key, values); }
		if (typeof english === "object") { english = values.count === 1 ? english.one : english.other; }
		return String(english).replace(/\{(\w+)\}/g, function (all, name) { return values[name] != null ? values[name] : all; });
	}
	// The page's language (<html lang>), not the browser's, so the dates read as the rest of the page.
	function pageLanguage() { return document.documentElement.lang || "en"; }
	function size(n) { n = Number(n) || 0; return n < 1024 ? n + " B" : n < 1048576 ? Math.round(n / 1024) + " KB" : (n / 1048576).toFixed(1) + " MB"; }
	function day(s) { var d = new Date(s); return isNaN(d) ? "" : d.toLocaleDateString(pageLanguage(), { year: "numeric", month: "short", day: "numeric" }); }
	function kind(ext) { return /^pdf$/.test(ext) ? "pdf" : /^(doc|docx|odt|rtf)$/.test(ext) ? "word" : /^(xls|xlsx|ods|csv)$/.test(ext) ? "sheet" : /^(ppt|pptx|odp)$/.test(ext) ? "slides" : ""; }

	function load(box, words, done) {
		var body = new URLSearchParams({ folder: box.getAttribute("data-documents") || "*", words: words, returnUrl: location.href.split("#")[0] });
		fetch(base + "/api/Documents.cfc?method=readerList", { method: "POST", body: body, credentials: "same-origin", cache: "no-store" })
			.then(function (r) { if (!r.ok) { throw new Error(); } return r.json(); })
			.then(done)
			.catch(function () { done({ success: false }); });
	}

	function draw(box, data, words) {
		var list = box.querySelector(".gdResults"), note = box.querySelector(".gdNote"), count = 0;
		list.textContent = ""; note.textContent = ""; note.hidden = true;
		if (!data || !data.success) { list.appendChild(el("p", "", tx("documents.notLoaded", {}, "The documents couldn't be loaded. Please reload the page."))); return; }
		(data.groups || []).forEach(function (g) {
			var group = el("details"), head = el("summary", "", g.path), ul = el("ul", "gdList");
			group.open = true;
			head.appendChild(el("small", "", tx("documents.count", { count: g.documents.length }, { one: "{count} document", other: "{count} documents" })));
			g.documents.forEach(function (d) {
				var li = el("li"), what = el("div", "gdWhat"), link = el("a", "", d.name);
				count++;
				link.href = base + "/documents/get.cfm?id=" + encodeURIComponent(d.id);
				link.rel = "nofollow";
				what.appendChild(link);
				if (d.description) { what.appendChild(el("p", "", d.description)); }
				what.appendChild(el("div")).appendChild(el("small", "", [size(d.size), day(d.updated)].filter(Boolean).join(", ")));
				li.appendChild(el("span", "gdExt " + kind(d.ext), String(d.ext).toUpperCase()));
				li.appendChild(what);
				ul.appendChild(li);
			});
			group.appendChild(head); group.appendChild(ul); list.appendChild(group);
		});
		// Says nothing about what is hidden: the same words whether or not there is more.
		if (data.again && data.again.needed) {
			note.hidden = false;
			note.appendChild(document.createTextNode(tx("documents.confirmWorkAccount", {}, "It's time to confirm your work account, so documents shared with your groups may be missing.") + " "));
			note.appendChild(el("a", "", tx("documents.signInAgainWith", { provider: data.again.label }, "Sign in with {provider} again"))).href = data.again.url;
		} else if (!data.signedIn && data.canSignIn && !onPage) {
			note.hidden = false;
			note.appendChild(document.createTextNode(tx("documents.membersMayHave", {}, "Some documents may only be shown to members.") + " "));
			note.appendChild(el("a", "", tx("js.signIn", {}, "Sign in"))).href = base + "/documents/index.cfm";
		}
		if (!count) { list.appendChild(el("p", "", words ? tx("documents.noMatch", {}, "No documents match.") : tx("documents.none", {}, "There are no documents for you to open here."))); }
		box.querySelector(".gdTop").hidden = !count && !words;
	}

	function start(box, i) {
		if (box.getAttribute("data-ready")) { return; }
		box.setAttribute("data-ready", "1");
		box.textContent = "";
		var top = box.appendChild(el("div", "gdTop")), search = top.appendChild(el("input", "gdSearch")), last = "";
		search.type = "search"; search.placeholder = tx("documents.searchPlaceholder", {}, "Search by name or description"); search.setAttribute("aria-label", tx("documents.searchLabel", {}, "Search the documents")); search.maxLength = 200;
		top.hidden = true;
		box.appendChild(el("p", "gdNote")).hidden = true;
		box.appendChild(el("div", "gdResults")).setAttribute("aria-live", "polite");
		function show(words) {
			last = words;
			load(box, words, function (data) { if (words === last) { draw(box, data, words); } });   // an older answer that arrives late is dropped
		}
		search.addEventListener("input", function () { clearTimeout(waiting[i]); waiting[i] = setTimeout(function () { show(search.value.trim()); }, 300); });
		show("");
	}

	function init(options) {
		base = (options && options.baseUrl) || ""; onPage = !!(options && options.page);
		if (!document.getElementById("galaxieDocumentsCss")) {
			var style = el("style", "", css); style.id = "galaxieDocumentsCss"; document.head.appendChild(style);
		}
		Array.prototype.forEach.call(document.querySelectorAll(".galaxieDocuments[data-documents]"), start);
	}
	return { init: init };
})();
