/*
	Comment reactions (2026-11-16, owner): a thumbs up or down under each comment and reply, with counts.
	The comment html is cached and shared by every visitor, so the counts and the visitor's own choice are asked for after the page
	loads: one request per post (ProxyController getCommentReactions). A click saves it (saveCommentReaction); clicking the same
	one again takes it back. The visitor's own choice shows in the theme's primary color (k-primary).
	Loaded with the post's comments (blogContentHtml.cfm); galaxieLiveComments.js calls load() again after it refreshes the list.
	The address of api/Comments.cfc comes from this script tag's data-url.
*/
(function () {
	"use strict";
	if (window.galaxieCommentReactions) { return; }
	var script = document.currentScript;
	var url = script ? script.getAttribute("data-url") : "";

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
	}

	// Every comment inside root (the page, or one post's refreshed list): one request per post.
	function load(root) {
		root = root || document;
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
					byPost[postId].forEach(function (box) { show(box, (data || {})[box.getAttribute("data-comment-id")]); });
				})
				.catch(function () {});
		});
	}

	document.addEventListener("click", function (e) {
		var button = e.target.closest ? e.target.closest(".galaxieCommentReactions .galaxieReact") : null;
		if (!button || button.disabled) { return; }
		var box = button.closest(".galaxieCommentReactions");
		var body = new URLSearchParams({ commentId: box.getAttribute("data-comment-id"), vote: button.getAttribute("data-vote") });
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
