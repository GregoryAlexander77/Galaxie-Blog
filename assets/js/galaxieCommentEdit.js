/*
	Comment editing (2026-12-12, owner): the Edit button under a comment. See models/CommentEdits.cfc.
	The comment html is cached and shared by every visitor, so the button is hidden in it; this script asks once per post who may edit
	what (getCommentEditState) and shows it:
	- to an admin, on every comment;
	- to the comment's writer, signed in as a member, while Blog Options still lets them change it.
	Both open the Edit Comment window (includes/windows/editComment.cfm), with the comment form's Markdown editor. The change shows at
	once (a member's with "edited"), or a member's comment is taken off the page when it has to be approved again.
	The Comments grid's Edit button loads this script and calls galaxieCommentEdit.open(id, "admin", onSaved).
	Loaded with the post's comments (blogContentHtml.cfm). It runs again whenever galaxieCommentReactions.js loads the comments again
	(after live updates and when a member signs in or out). The address of api/Comments.cfc comes from this script tag's data-url, the
	blog's address from data-base.
*/
(function () {
	"use strict";
	if (window.galaxieCommentEdit) { return; }
	var script = document.currentScript;
	var url = script ? script.getAttribute("data-url") || "" : "";
	var base = script ? script.getAttribute("data-base") || "" : "";
	var timers = [];
	var afterSave = null;

	function minutesText(seconds) {
		var m = Math.max(1, Math.ceil(seconds / 60));
		if (m >= 120 && m % 60 === 0) { return tx("js.hours", { count: m / 60 }, (m / 60) + " hours"); }
		return tx("js.minutes", { count: m }, m === 1 ? "1 minute" : m + " minutes");
	}

	// The page's language, for api/Comments.cfc's messages (Application.cfc languageRequest reads this header, as for $.ajax in blogJsContent.cfm).
	function headers() { return document.documentElement.lang ? { "X-Galaxie-Language": document.documentElement.lang } : {}; }

	function hide(button) {
		button.style.display = "none";
		button.removeAttribute("data-edit-mode");
	}

	function show(button, mode, secondsLeft) {
		button.setAttribute("data-edit-mode", mode);
		button.style.display = "";
		if (mode === "member") {
			button.title = tx("comments.canChangeFor", { time: minutesText(secondsLeft) }, "You can change your comment for " + minutesText(secondsLeft) + " more");
			// Hidden again when the time is up (the server checks it too).
			timers.push(setTimeout(function () { hide(button); }, Math.min(secondsLeft, 86400) * 1000));
		} else {
			button.title = "Edit this comment (admin)";
		}
	}

	// Every Edit button inside root (the page, or one post's refreshed list): one request per post.
	function load(root) {
		root = root || document;
		var byPost = {};
		Array.prototype.forEach.call(root.querySelectorAll(".galaxieCommentEditLink[data-post-id]"), function (button) {
			var postId = button.getAttribute("data-post-id");
			(byPost[postId] = byPost[postId] || []).push(button);
		});
		if (root === document) {
			timers.forEach(clearTimeout);
			timers = [];
		}
		Object.keys(byPost).forEach(function (postId) {
			fetch(url + "?method=getCommentEditState&postId=" + encodeURIComponent(postId), { credentials: "same-origin", cache: "no-store", headers: headers() })
				.then(function (r) { return r.ok ? r.json() : {}; })
				.then(function (data) {
					if (typeof data === "string") { try { data = JSON.parse(data); } catch (e) { data = {}; } }
					data = data || {};
					var mine = data.comments || {};
					byPost[postId].forEach(function (button) {
						var id = button.getAttribute("data-comment-id");
						if (data.admin) { show(button, "admin", 0); }
						else if (mine[id] > 0) { show(button, "member", Number(mine[id])); }
						else { hide(button); }
					});
				})
				.catch(function () {});
		});
	}

	// What the comment form sends (blogJsContent.cfm bypassScriptProtection): past Global Script Protection, so code can be quoted.
	function pack(s) {
		if (typeof window.bypassScriptProtection === "function") { return window.bypassScriptProtection(s); }
		return "galaxie64:" + btoa(unescape(encodeURIComponent(s || ""))).replace(/=+$/, "").replace(/\+/g, "-").replace(/\//g, "_");
	}

	// The page's words (window.galaxieT, lang/<code>/public.json), with the English kept here for a page without them.
	function tx(key, values, english) { return window.galaxieT && window.galaxieText && window.galaxieText[key] != null ? window.galaxieT(key, values) : english; }

	function say(title, message) {
		if (window.kendo && kendo.ui && kendo.ui.ExtAlertDialog) {
			kendo.ui.ExtAlertDialog.show({ title: title, message: $("<div/>").text(message).html(), icon: "k-ext-information" });
		} else {
			window.alert(message);
		}
	}

	function closeWindow() {
		var w = $("#editCommentWindow").data("kendoWindow");
		if (w) { w.destroy(); } else { $("#editCommentWindow").remove(); }
	}

	function openWindow(commentId, mode, onSaved) {
		afterSave = typeof onSaved === "function" ? onSaved : null;
		// The comment box's editor (commentFormatting.cfm) works on the box with the id comments: one comment window at a time.
		if ($("#addCommentWindow").length) { var add = $("#addCommentWindow").data("kendoWindow"); if (add) { add.destroy(); } else { $("#addCommentWindow").remove(); } }
		if ($("#editCommentWindow").length) { closeWindow(); }
		var narrow = window.innerWidth < 700;
		$(document.body).append('<div id="editCommentWindow"></div>');
		$("#editCommentWindow").kendoWindow({
			title: tx("comments.editTitle", {}, "Edit Comment"),
			actions: ["Close"],
			modal: false,
			resizable: !narrow,
			draggable: !narrow,
			width: narrow ? "95%" : "60%",
			height: narrow ? "85%" : "60%",
			iframe: false,
			content: base + "/includes/windows/editComment.cfm?commentId=" + encodeURIComponent(commentId) + "&mode=" + (mode === "admin" ? "admin" : "member"),
			close: function () { setTimeout(closeWindow, 0); }
		}).data("kendoWindow").center();
	}

	function markEdited(commentId, edited, editedDate, editedTime) {
		var head = document.getElementById("c" + commentId);
		var cell = head ? head.querySelector("td") : null;
		if (!cell || cell.querySelector(".galaxieCommentEdited")) { return; }
		var mark = document.createElement("span");
		mark.className = "galaxieCommentEdited";
		mark.textContent = tx("comments.edited", {}, "edited");
		if (editedDate && editedTime) { mark.title = tx("comments.editedOn", { date: editedDate, time: editedTime }, "Edited " + editedDate + " at " + editedTime); }
		else if (edited) { mark.title = "Edited " + edited; }
		// The header ends with a stray </p>, which the browser turns into an empty paragraph: the mark goes in front of it.
		var after = cell.querySelector("p");
		cell.insertBefore(document.createTextNode(" \u00b7 "), after);
		cell.insertBefore(mark, after);
	}

	// The Save button of the Edit Comment window, and an admin's Save and Approve (approve = true).
	function save(commentId, approve) {
		var box = document.getElementById("comments");
		var csrf = document.getElementById("editCommentCsrf");
		var modeField = document.getElementById("editCommentMode");
		var admin = modeField && modeField.value === "admin";
		var buttons = [document.getElementById("editCommentSave"), document.getElementById("editCommentApprove")];
		function disable(on) { buttons.forEach(function (button) { if (button) { button.disabled = on; } }); }
		var text = box ? box.value : "";
		if (!$.trim(text)) { say(tx("comments.emptyTitle", {}, "Your comment is empty"), tx("comments.empty", {}, "Type your comment, or close this window to keep it as it was.")); return; }
		disable(true);
		var body = new URLSearchParams({ commentId: commentId, comment: pack(text) });
		body.append(admin ? "csrfToken" : "csrf", csrf ? csrf.value : "");
		if (admin && approve) { body.append("approve", "true"); }
		fetch(url + "?method=" + (admin ? "adminEditComment" : "memberEditComment"), { method: "POST", credentials: "same-origin", body: body, headers: headers() })
			.then(function (r) { return r.ok ? r.json() : null; })
			.then(function (answer) {
				if (typeof answer === "string") { try { answer = JSON.parse(answer); } catch (e) { answer = null; } }
				if (!answer || !answer.success) {
					say(tx("comments.notSavedTitle", {}, "Your change wasn't saved"), (answer && answer.message) || tx("comments.notSaved", {}, "Your change couldn't be saved. Please try again."));
					return;
				}
				var div = document.querySelector('.galaxieCommentText[data-comment-id="' + commentId + '"]');
				if (answer.moderated) {
					if (div) {
						div.textContent = "";
						var note = document.createElement("p");
						note.innerHTML = "<em></em>";
						note.firstChild.textContent = tx("comments.savedWaiting", {}, "Your change is saved. Your comment is waiting for approval and shows again once it's approved.");
						div.appendChild(note);
					}
					var edit = document.querySelector('.galaxieCommentEditLink[data-comment-id="' + commentId + '"]');
					if (edit) { hide(edit); }
				} else if (div && answer.html) {
					// formatComment's html: the server encodes everything the member typed.
					div.innerHTML = answer.html;
					if (window.Prism && typeof Prism.highlightAllUnder === "function") { try { Prism.highlightAllUnder(div); } catch (e) {} }
					if (!admin && String(answer.unchanged) !== "true") { markEdited(commentId, answer.edited, answer.editedDate, answer.editedTime); }
				}
				closeWindow();
				if (afterSave) { try { afterSave(answer); } catch (e) {} }
			})
			.catch(function () { say(tx("comments.notSavedTitle", {}, "Your change wasn't saved"), tx("comments.notSaved", {}, "Your change couldn't be saved. Please try again.")); })
			.then(function () { disable(false); });
	}

	document.addEventListener("click", function (e) {
		var button = e.target.closest ? e.target.closest(".galaxieCommentEditLink") : null;
		if (!button) { return; }
		var id = button.getAttribute("data-comment-id");
		var mode = button.getAttribute("data-edit-mode");
		if (mode === "admin" || mode === "member") { openWindow(id, mode); }
	});

	window.galaxieCommentEdit = { load: load, save: save, close: closeWindow, open: openWindow };

	function start() {
		// Whenever the reactions are loaded again, so are the Edit buttons (live updates, signing in or out).
		var reactions = window.galaxieCommentReactions;
		if (reactions && typeof reactions.load === "function" && !reactions.galaxieEditHooked) {
			var original = reactions.load;
			reactions.load = function (root) { var result = original.apply(this, arguments); load(root); return result; };
			reactions.galaxieEditHooked = true;
		}
		load();
	}
	if (document.readyState === "loading") { document.addEventListener("DOMContentLoaded", start); } else { start(); }
})();
