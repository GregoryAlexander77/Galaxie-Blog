/*
	Comment reactions (2026-11-16, owner): a thumbs up or down under each comment and reply, with counts.
	The comment html is cached and shared by every visitor, so the counts and the visitor's own choice are asked for after the page
	loads: one request per post (getCommentReactions). A click saves it (saveCommentReaction); clicking the same
	one again takes it back. The visitor's own choice shows in the theme's primary color (k-primary).
	Loaded with the post's comments (blogContentHtml.cfm); galaxieLiveComments.js calls load() again after it refreshes the list.
	The address of api/Comments.cfc comes from this script tag's data-url.

	Liked by (2026-12-07, owner): "Liked by Ann, Bob and 3 others" next to the buttons. Only the names of people who liked a comment
	while signed in and haven't turned their name off in My account; everyone else is one of the others. All the names are in the
	line's tooltip. A signed-in visitor whose name would show sees a short notice by the buttons of the first comment, with a link to
	My account where they can turn it off. Names are set as text, never as html.
*/
(function () {
	"use strict";
	if (window.galaxieCommentReactions) { return; }
	var script = document.currentScript;
	var url = script ? script.getAttribute("data-url") || "" : "";
	var shown = 3;

	function addStyles() {
		if (document.getElementById("galaxieCommentReactionStyles")) { return; }
		var style = document.createElement("style");
		style.id = "galaxieCommentReactionStyles";
		style.textContent =
			".galaxieLikedBy { font-size: 13px; margin-right: 8px; opacity: 0.85; cursor: default; }" +
			".galaxieLikedBy[hidden], .galaxieLikeNotice[hidden] { display: none; }" +
			".galaxieLikeNotice { flex-basis: 100%; order: 3; font-size: 12px; opacity: 0.8; margin-top: 4px; }" +
			".galaxieLikeNotice button { background: none; border: 0; padding: 0; font: inherit; color: inherit; text-decoration: underline; cursor: pointer; }" +
			// 2026-12-07: the buttons and Reply keep their size next to a long Liked by line; on phones the line goes under the buttons.
			".galaxieCommentReactions .galaxieReact, .galaxieCommentReactions .galaxieReactCount, .galaxieCommentFooter .galaxieCommentReplyLink { flex-shrink: 0; }" +
			".galaxieCommentReactions .galaxieLikedBy { min-width: 0; }" +
			"@media (max-width: 600px) {" +
				".galaxieCommentReactions { flex-wrap: wrap; flex: 1 1 0; min-width: 0; }" +
				".galaxieCommentReactions .galaxieLikedBy { flex-basis: 100% !important; order: 3 !important; margin: 4px 0 0 !important; }" +
			"}";
		document.head.appendChild(style);
	}

	// The page's words (window.galaxieT, lang/<code>/public.json), with the English kept here for a page without them.
	function tx(key, values, english) { return window.galaxieT && window.galaxieText && window.galaxieText[key] != null ? window.galaxieT(key, values) : english; }
	function likedByLine(list, others) {
		var all = list.join(", ");
		if (others > 0) { return tx("comments.likedByOthers", { names: all, count: others }, "Liked by " + all + " and " + others + (others === 1 ? " other" : " others")); }
		if (list.length > 1) {
			var first = list.slice(0, -1).join(", "), last = list[list.length - 1];
			all = tx("comments.namesAnd", { names: first, last: last }, first + " and " + last);
		}
		return tx("comments.likedBy", { names: all }, "Liked by " + all);
	}

	function likedByText(names, others) {
		var list = names.slice(0, shown);
		others = others + Math.max(0, names.length - shown);
		if (!list.length) { return ""; }
		return likedByLine(list, others);
	}

	function likedBy(box) {
		var line = box.querySelector(".galaxieLikedBy");
		if (!line) {
			line = document.createElement("span");
			line.className = "galaxieLikedBy";
			line.hidden = true;
			line.style.marginLeft = "4px";
			box.appendChild(line);
		}
		return line;
	}

	function show(box, info) {
		info = info || { up: 0, down: 0, mine: 0 };
		Array.prototype.forEach.call(box.querySelectorAll(".galaxieReactCount"), function (el) {
			el.textContent = String(el.getAttribute("data-vote") === "1" ? (info.up || 0) : (info.down || 0));
		});
		Array.prototype.forEach.call(box.querySelectorAll(".galaxieReact"), function (b) {
			var on = Number(b.getAttribute("data-vote")) === Number(info.mine || 0);
			b.classList.toggle("k-primary", on);
			b.setAttribute("aria-pressed", on ? "true" : "false");
		});
		if (info.names) {
			var names = Array.isArray(info.names) ? info.names.map(String) : [];
			var others = Math.max(0, Number(info.up || 0) - Number(info.namedUp || 0));
			var line = likedBy(box);
			var text = likedByText(names, others);
			line.textContent = text;
			line.title = names.length > shown ? (others ? likedByLine(names, others) : tx("comments.likedBy", { names: names.join(", ") }, "Liked by " + names.join(", "))) : "";
			line.hidden = !text;
		}
	}

	// The notice, once per post, under the buttons of its first comment: only to a signed-in visitor whose name would show.
	function notice(boxes, me) {
		if (!boxes.length) { return; }
		var footer = boxes[0].closest(".galaxieCommentFooter") || boxes[0].parentNode;
		var old = footer.querySelector(".galaxieLikeNotice");
		if (!me || !me.named) { if (old) { old.hidden = true; } return; }
		if (old) { old.hidden = false; return; }
		var note = document.createElement("div");
		note.className = "galaxieLikeNotice";
		note.appendChild(document.createTextNode(tx("comments.likeNotice", {}, "You're signed in: your name shows on the comments you like.") + " "));
		// 2026-12-07: the link for every signed-in member (not the blog's author, who has no My account). members.js may load after
		// this script, so galaxieMembers is looked up when the link is clicked.
		if (me.member) {
			var link = document.createElement("button");
			link.type = "button";
			link.textContent = tx("comments.likeNoticeChange", {}, "Change this in My account");
			link.addEventListener("click", function () {
				var members = window.galaxieMembers;
				if (!members) { return; }
				if (typeof members.openReactions === "function") { members.openReactions(); }
				else if (typeof members.openAccount === "function") { members.openAccount(); }
			});
			note.appendChild(link);
		}
		footer.style.flexWrap = "wrap";
		footer.appendChild(note);
	}

	// Every comment inside root (the page, or one post's refreshed list): one request per post.
	function load(root) {
		root = root || document;
		addStyles();
		var byPost = {};
		Array.prototype.forEach.call(root.querySelectorAll(".galaxieCommentReactions[data-post-id]"), function (box) {
			var postId = box.getAttribute("data-post-id");
			(byPost[postId] = byPost[postId] || []).push(box);
		});
		Object.keys(byPost).forEach(function (postId) {
			fetch(url + "?method=getCommentReactions&postId=" + encodeURIComponent(postId), { credentials: "same-origin", cache: "no-store" })
				.then(function (r) { return r.ok ? r.json() : {}; })
				.then(function (data) {
					if (typeof data === "string") { try { data = JSON.parse(data); } catch (e) { data = {}; } }
					data = data || {};
					byPost[postId].forEach(function (box) { show(box, data[box.getAttribute("data-comment-id")] || { up: 0, down: 0, mine: 0, names: [], namedUp: 0 }); });
					notice(byPost[postId], data.me);
				})
				.catch(function () {});
		});
	}

	document.addEventListener("click", function (e) {
		var button = e.target.closest ? e.target.closest(".galaxieCommentReactions .galaxieReact") : null;
		if (!button || button.disabled) { return; }
		var box = button.closest(".galaxieCommentReactions");
		var body = new URLSearchParams({ commentId: box.getAttribute("data-comment-id"), vote: button.getAttribute("data-vote"), postId: box.getAttribute("data-post-id") || "0" });
		Array.prototype.forEach.call(box.querySelectorAll(".galaxieReact"), function (b) { b.disabled = true; });
		fetch(url + "?method=saveCommentReaction", { method: "POST", credentials: "same-origin", body: body })
			.then(function (r) { return r.ok ? r.json() : null; })
			.then(function (answer) {
				if (typeof answer === "string") { try { answer = JSON.parse(answer); } catch (err) { answer = null; } }
				if (answer && answer.success) { show(box, answer); }
			})
			.catch(function () {})
			.then(function () { Array.prototype.forEach.call(box.querySelectorAll(".galaxieReact"), function (b) { b.disabled = false; }); });
	});

	window.galaxieCommentReactions = { load: load };
	if (document.readyState === "loading") { document.addEventListener("DOMContentLoaded", function () { load(); }); } else { load(); }
})();
