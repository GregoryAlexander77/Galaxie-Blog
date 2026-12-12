<!--- Trusted Commenters (window 125, 2026-11-07, owner: "allow admins to auto approve posts from certain members that have used the
login process ... I don't want to allow everyone to auto approve, we need another interface to select certain users"). The owner picks
members here; a comment from one of them is approved straight away while they are signed in as that member (ProxyController.cfc
postCommentSubscribe, Members.cfc getTrustedCommenter). The email typed in the comment form never counts, because anyone can type it.
The list starts empty. Only members who have signed in (so their address is confirmed) can be added.
Add a person is a Kendo AutoComplete (2026-12-12, owner: "Ben is not coming up in the search, can you make that a Kendo autosuggest"):
picking a name adds them. Members who can't be added yet (never signed in, or blocked) are listed too, greyed out, with the reason. --->
<cfsilent>
<cfscript>
	tcBlockClass = HtmlUtilsObj.getKendoClass('');
	tcModerated = application.BlogOptionDbObj.getBlogModerated();
	tcMembersOn = structKeyExists(application, "members") and application.members.isEnabled();
</cfscript>
</cfsilent>
<style>
	#trustedCommentersWindow .k-button .fontAwesomeIcon { margin-right: 6px; }
	.tcSearch { display: flex; gap: 8px; align-items: center; flex-wrap: wrap; }
	.tcSearch .k-autocomplete { flex: 1 1 260px; max-width: 420px; }
	.tcNote:empty { display: none; }
	.tcPick { display: block; line-height: 1.3; padding: 2px 0; }
	.tcPick .tcSub { display: block; font-size: 85%; opacity: .75; }
	.tcPick.tcCannot { opacity: .55; cursor: not-allowed; }
	.tcList div.tcRow { display: flex; align-items: center; gap: 10px; padding: 6px 4px; border-top: 1px solid rgba(128,128,128,.25); }
	.tcRow .tcWho { flex: 1 1 auto; }
	.tcRow .tcMeta { opacity: .75; font-size: 90%; white-space: nowrap; }
	.tcEmpty { padding: 8px 4px; opacity: .8; }
</style>
<cfoutput>
<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0">
	<tr><td class="#tcBlockClass#">
		Their comments skip approval while they're signed in with their member account. <a href="https://galaxieblog.org/comments-and-moderation##trusted-commenters" target="_blank" rel="noopener">Learn more</a>
		<cfif not tcModerated><blockquote class="k-notification-info"><p><strong>Comment moderation is off on this blog</strong>, so every comment appears straight away
		anyway; the list only matters while comments wait for approval.</p></blockquote></cfif>
		<cfif not tcMembersOn><blockquote class="k-notification-info"><p><strong>Member accounts are off</strong>, so nobody can sign in as a member and the list has no effect.
		Turn them on in <a href="javascript:createAdminInterfaceWindow(38);">Blog Options</a> (Member Accounts).</p></blockquote></cfif>
	</td></tr>
	<tr><td class="#tcBlockClass#">
		<strong>Add a person</strong><br>
		<span class="k-form-hint">Type part of a name or email address and pick the person. Only members who have signed in at least once can be added: signing in confirms their email address.</span>
		<div class="tcSearch" style="margin-top: 6px;">
			<input type="text" id="tcSearchBox" placeholder="Type part of a name or email address" aria-label="Find a member by name or email" autocomplete="off">
		</div>
		<div class="k-form-hint tcNote" id="tcNote" role="status" aria-live="polite"></div>
	</td></tr>
	<tr><td class="#tcBlockClass#">
		<strong>Trusted commenters</strong>
		<div class="tcList" id="tcList"><div class="tcEmpty">Loading...</div></div>
	</td></tr>
</table>
</cfoutput>
<script>
(function () {
	var BASE = "<cfoutput>#application.baseUrl#</cfoutput>";
	var CSRF = "<cfoutput>#csrfToken#</cfoutput>";
	function esc(s) { return $("<div/>").text(String(s == null ? "" : s)).html(); }
	function call(method, data, done) {
		jQuery.ajax({
			type: "post", url: BASE + "/api/Comments.cfc?method=" + method, dataType: "json",
			data: $.extend({ csrfToken: CSRF }, data || {}),
			success: function (r) {
				if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
				done(r && typeof r === "object" ? r : { success: false, message: "Unexpected answer from the server." });
			},
			error: function (jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } else { done({ success: false, message: "The server could not be reached." }); } }
		});
	}

	function drawList() {
		call("getTrustedCommenters", {}, function (r) {
			var box = $("#tcList").empty();
			var rows = (r && r.data) || [];
			if (!rows.length) { box.append('<div class="tcEmpty">Nobody yet. Find a member above to add them.</div>'); return; }
			$.each(rows, function (i, m) {
				var row = $('<div class="tcRow"></div>');
				var who = $('<span class="tcWho"></span>').append($("<strong></strong>").text(m.name), " ", $('<span class="k-form-hint"></span>').text(m.email));
				if (m.status !== "active") { who.append(' <span class="k-form-hint">(blocked: their comments wait)</span>'); }
				var meta = $('<span class="tcMeta"></span>').text("Added " + m.added + (m.addedBy ? " by " + m.addedBy : "") + " · " + m.comments + (m.comments === 1 ? " comment" : " comments") + " showing since");
				var remove = $('<button type="button" class="k-button normalFontWeight" title="Their next comments wait for your approval again"><i class="fontAwesomeIcon fas fa-user-minus"></i>Remove</button>');
				remove.on("click", function () {
					galaxieConfirm("Take " + m.name + " off the list?", "Their next comments will wait for your approval again. Comments already showing stay as they are.", function () {
						call("removeTrustedCommenter", { memberId: m.memberId }, function (res) {
							if (res.success) { drawList(); } else { alert2("Not removed", res.message || "Please try again."); }
						});
					});
				});
				row.append(who, meta, remove);
				box.append(row);
			});
		});
	}

	<!--- Add a person: a Kendo AutoComplete. The server finds members who aren't on the list (api/Comments.cfc findMembersToTrust);
	the ones who can't be added are shown greyed out with the reason, and picking one of them does nothing. --->
	var lastTerm = "";
	var source = new kendo.data.DataSource({
		serverFiltering: true,
		transport: {
			read: function (o) {
				var f = o.data && o.data.filter && o.data.filter.filters && o.data.filter.filters[0];
				var term = $.trim(f ? String(f.value) : ($("#tcSearchBox").val() || ""));
				lastTerm = term;
				if (term.length < 2) { o.success([]); return; }
				call("findMembersToTrust", { term: term }, function (r) {
					<!--- An answer to an older search (the person kept typing) is not shown over the newer one. --->
					if (term !== lastTerm) { return; }
					o.success((r && r.data) || []);
				});
			}
		}
	});
	function pick(m) {
		var sub = [];
		if (m.email && m.email !== m.name) { sub.push(esc(m.email)); }
		if (!m.canAdd) { sub.push(esc(m.reason === "blocked" ? "Blocked: unblock them in Members first" : (m.reason === "hasn't signed in yet" ? "Hasn't signed in yet" : (m.reason || "Can't be added")))); }
		return '<span class="tcPick' + (m.canAdd ? '' : ' tcCannot') + '"><strong>' + esc(m.name) + '</strong>' + (sub.length ? '<span class="tcSub">' + sub.join(" &middot; ") + '</span>' : '') + '</span>';
	}
	var picker = $("#tcSearchBox").kendoAutoComplete({
		dataSource: source,
		dataTextField: "name",
		filter: "contains",
		minLength: 2,
		delay: 250,
		height: 320,
		clearButton: false,
		template: pick,
		noDataTemplate: function () { return "No member matches &ldquo;" + esc(lastTerm) + "&rdquo;. Members show up here once they have an account."; },
		select: function (e) {
			e.preventDefault();
			var m = this.dataItem(e.item);
			var me = this;
			if (!m) { return; }
			if (!m.canAdd) {
				$("#tcNote").text(m.name + (m.reason === "blocked" ? " is blocked, so they can't be added. Unblock them in Members first." : " hasn't signed in yet, so their email address isn't confirmed. They can be added once they have."));
				return;
			}
			setTimeout(function () { me.value(""); me.close(); }, 0);
			$("#tcNote").text("Adding " + m.name + "...");
			call("addTrustedCommenter", { memberId: m.memberId }, function (res) {
				if (res.success) { $("#tcNote").text(m.name + " was added."); drawList(); }
				else { $("#tcNote").text(""); alert2("Not added", res.message || "Please try again."); }
			});
		}
	}).data("kendoAutoComplete");
	$("#tcSearchBox").on("keydown", function (e) { if (e.key === "Escape") { picker.value(""); picker.close(); } });
	drawList();
})();
</script>
