/*
	galaxieDiff (2026-11-18, owner): shows what changed between two copies of a post, with removed words struck through in red and
	added words in green. Used by the Revision history window (admin/adminInterface/postRevisions.cfm) and Edit Post's autosave bar
	(postDetail.cfm). The text is compared as people read it (the HTML turned into plain text, a blank line between blocks), word by word;
	the post header, CSS and JavaScript line by line; categories and tags as added and removed names.
	The comparing itself is jsdiff (https://github.com/kpdecker/jsdiff, BSD license), loaded from cdnjs the first time it's needed.

	galaxieDiff.show(container, older, newer, olderLabel, newerLabel)
		older/newer: { title, description, body, header, css, javaScript, categories: [], tags: [] } - any of them may be missing.
*/
(function () {
	var jsdiffUrl = "https://cdnjs.cloudflare.com/ajax/libs/jsdiff/5.2.0/diff.min.js";
	var loading = null;

	function load() {
		if (window.Diff && window.Diff.diffWords) { return $.Deferred().resolve().promise(); }
		if (!loading) {
			loading = $.ajax({ url: jsdiffUrl, dataType: "script", cache: true }).fail(function () { loading = null; });
		}
		return loading;
	}

	/* The text as people read it. DOMParser builds a document that is never shown, so nothing in the HTML runs or loads. */
	function toText(html) {
		if (!html) { return ""; }
		var doc = new DOMParser().parseFromString("<!doctype html><body>" + html, "text/html");
		$(doc.body).find("script, style, template").remove();
		$(doc.body).find("br").each(function () { this.replaceWith(doc.createTextNode("\n")); });
		$(doc.body).find("p, div, h1, h2, h3, h4, h5, h6, li, pre, blockquote, tr, table, ul, ol, hr, figure, figcaption, section, article").each(function () {
			this.appendChild(doc.createTextNode("\n\n"));
		});
		$(doc.body).find("img").each(function () {
			var alt = this.getAttribute("alt");
			this.replaceWith(doc.createTextNode(alt ? "[picture: " + alt + "]" : "[picture]"));
		});
		return (doc.body.textContent || "")
			.replace(/ /g, " ")
			.replace(/[ \t]+\n/g, "\n")
			.replace(/\n{3,}/g, "\n\n")
			.trim();
	}

	function esc(s) { return $("<span></span>").text(s).html(); }

	/* Long stretches that didn't change are shortened, so the changes stand out. */
	function shorten(s, keep) {
		if (s.length <= keep * 2 + 40) { return esc(s); }
		return esc(s.slice(0, keep)) + '<span class="galaxieDiffGap"> … </span>' + esc(s.slice(-keep));
	}

	function partsHtml(parts, shortenSame) {
		return parts.map(function (p) {
			if (p.added) { return '<ins class="galaxieDiffAdd">' + esc(p.value) + "</ins>"; }
			if (p.removed) { return '<del class="galaxieDiffRemove">' + esc(p.value) + "</del>"; }
			return shortenSame ? shorten(p.value, 160) : esc(p.value);
		}).join("");
	}

	function listChange(a, b) {
		a = a || []; b = b || [];
		var removed = a.filter(function (x) { return b.indexOf(x) < 0; });
		var added = b.filter(function (x) { return a.indexOf(x) < 0; });
		if (!removed.length && !added.length) { return ""; }
		return removed.map(function (x) { return '<del class="galaxieDiffRemove">' + esc(x) + "</del>"; })
			.concat(added.map(function (x) { return '<ins class="galaxieDiffAdd">' + esc(x) + "</ins>"; })).join(" ");
	}

	function style() {
		if (document.getElementById("galaxieDiffStyle")) { return; }
		$("head").append('<style id="galaxieDiffStyle">'
			+ ".galaxieDiff h4 { margin: 14px 0 4px; }"
			+ ".galaxieDiffIntro { display: block; font-size: 0.9em; opacity: 0.85; margin: 0 0 6px; }"
			+ ".galaxieDiffBox { white-space: pre-wrap; word-break: break-word; overflow-wrap: anywhere; line-height: 1.6; border: 1px solid rgba(128,128,128,.4); padding: 8px 10px; max-height: 420px; overflow: auto; }"
			+ ".galaxieDiffBox.code { font-family: Consolas, Menlo, monospace; font-size: 0.85em; }"
			+ ".galaxieDiffAdd { background: rgba(46,160,67,.28); text-decoration: none; }"
			+ ".galaxieDiffRemove { background: rgba(248,81,73,.28); text-decoration: line-through; }"
			+ ".galaxieDiffGap { opacity: .6; }"
			+ "</style>");
	}

	window.galaxieDiff = {
		toText: toText,
		show: function (container, older, newer, olderLabel, newerLabel) {
			var box = $(container);
			older = older || {}; newer = newer || {};
			box.html("<p>Comparing…</p>").show();
			load().done(function () {
				style();
				var D = window.Diff, out = [], html;
				var intro = '<p class="galaxieDiffIntro">From <b>' + esc(olderLabel) + "</b> to <b>" + esc(newerLabel) + '</b>. <del class="galaxieDiffRemove">Struck through</del> was taken out, <ins class="galaxieDiffAdd">highlighted</ins> was added.</p>';
				var words = function (label, a, b, shortenSame) {
					a = a || ""; b = b || "";
					if (a === b) { return; }
					out.push("<h4>" + esc(label) + '</h4><div class="galaxieDiffBox">' + partsHtml(D.diffWords(a, b), shortenSame) + "</div>");
				};
				var lines = function (label, a, b) {
					a = a || ""; b = b || "";
					if (a === b) { return; }
					out.push("<h4>" + esc(label) + '</h4><div class="galaxieDiffBox code">' + partsHtml(D.diffLines(a, b), true) + "</div>");
				};
				words("Title", older.title, newer.title, false);
				words("Description", older.description, newer.description, false);
				words("Text", toText(older.body), toText(newer.body), true);
				if ((older.body || "") !== (newer.body || "") && toText(older.body) === toText(newer.body)) {
					out.push("<h4>Text</h4><p>The words are the same; only the formatting, links or pictures changed.</p>");
				}
				html = listChange(older.categories, newer.categories);
				if (html) { out.push("<h4>Categories</h4><p>" + html + "</p>"); }
				html = listChange(older.tags, newer.tags);
				if (html) { out.push("<h4>Tags</h4><p>" + html + "</p>"); }
				lines("Post header", older.header, newer.header);
				lines("CSS", older.css, newer.css);
				lines("JavaScript", older.javaScript, newer.javaScript);
				box.html('<div class="galaxieDiff">' + intro + (out.length ? out.join("") : "<p>No differences in the title, description, text, categories, tags, header, CSS or JavaScript. Something else changed, such as the hero or a setting.</p>") + "</div>");
			}).fail(function () {
				box.html("<p>The comparison couldn't load (it needs cdnjs.cloudflare.com). Please try again.</p>");
			});
		}
	};
})();
