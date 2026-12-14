<!--- Auto-post to social media: its section in the post editor (2026-12-13, owner: "allow the author to select what posts go to what
service", and by category). admin/adminInterface/postDetail.cfm includes it above Submit (Plugins.cfc getPostEditorSections), with
plugin, postEditorPost ({ id, isPage, released, categoryIds, tagIds }), thisContentClass, thisColSpan, smallScreen and csrfToken.

One tile for each network that is on, like Send a post now and Blog Options > Sharing > Buttons (.galaxieChoiceTiles): the box, the
icon and the name, a picked tile shaded a little. They start ticked from the rules (Integrations, Post to social media, Which
posts go where) for the post's categories and tags, and follow the Categories and Tags boxes as they change, until the author changes a tile: then the
author's picks stay, and "Use the rules" brings the rules back. A network that has the post already shows Sent.

The picks are saved just before the post (window.galaxiePostEditorBeforeSave), through api/Plugins.cfc postEditorAction (anyone who
may edit posts) and Plugin.cfc postEditorAction "savePicks": a postNetworks record when the author changed the tiles, none otherwise
(then the rules decide when it goes live). --->
<cfif not structKeyExists(variables, "plugin") or not isObject(variables.plugin) or not structKeyExists(variables, "postEditorPost")><cfexit method="exitTemplate"></cfif>
<cfsilent>
<cfscript>
	peInstance = application.blog.plugins.getLoaded(plugin.getName());
	peState = isObject(peInstance) ? peInstance.getEditorState(postEditorPost.id) : { "networks": [] };
	// Pages go only with "Pages too" on (What to post); a post or page that can't go anywhere gets no section.
	peShow = arrayLen(peState.networks) gt 0 and (not postEditorPost.isPage or peState.pages);
	if (peShow) {
		pePicked = {};
		for (peNet in peState.networks) {
			pePicked[peNet.key] = peState.picks.chosen ? arrayFindNoCase(peState.picks.networks, peNet.key) gt 0 : true;
		}
		peLabelOf = function (required struct net) {
			return net.key eq "mastodon" ? net.label & " (your account)" : net.label;
		};
		peNetworksJson = serializeJSON(peState.networks);
	}
</cfscript>
</cfsilent>
<cfif peShow>
<cfoutput>
	<!-- Border -->
	<tr height="2px">
		<td align="left" valign="top" colspan="#thisColSpan#" class="#thisContentClass#"></td>
	</tr>
	<cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	<tr height="2px">
		<td align="left" valign="top" colspan="2" class="border #thisContentClass#"></td>
	</tr>
	<cfsavecontent variable="peTiles">
		<div class="galaxieChoiceTiles apPostTo<cfif smallScreen> apSmall</cfif>" id="apPostTo" role="group" aria-label="Post to social media">
		<cfloop array="#peState.networks#" index="peNet">
			<div class="shareNetworkTile apPostTile<cfif peNet.sent> apSent</cfif>" data-net="#peNet.key#" title="#encodeForHtmlAttribute(peNet.sent ? peLabelOf(peNet) & ' has this post already.' : (arrayLen(peNet.categories) or arrayLen(peNet.tags) ? peLabelOf(peNet) & ' takes some categories or tags only (Integrations, Post to social media).' : peLabelOf(peNet) & ' takes every post.'))#">
				<input type="checkbox" class="k-checkbox apPick" id="apPick_#peNet.key#" value="#peNet.key#"<cfif peNet.sent or pePicked[peNet.key]> checked</cfif><cfif peNet.sent> disabled</cfif>>
				<label for="apPick_#peNet.key#"><i class="#peNet.icon# shareNetworkIcon" aria-hidden="true"></i> #encodeForHtml(peLabelOf(peNet))#</label>
				<cfif peNet.sent><span class="apSentTag" title="Sent: #encodeForHtmlAttribute(peLabelOf(peNet))# has this post already"><i class="fa-solid fa-circle-check" aria-hidden="true"></i><span class="apSentWord"> Sent</span></span></cfif>
			</div>
		</cfloop>
			<!--- The note sits on the tiles' row, after the last one (owner, 2026-12-13: "to save a bit of room"); it wraps below when there's no room. --->
			<div class="k-form-hint apPostToHint">
				<span id="apPostToWhy"></span>
				<a href="##" id="apPostToReset" style="display: none" title="Tick the networks again from your rules (Integrations, Post to social media, Which posts go where)">Use the rules</a>
			</div>
		</div>
	</cfsavecontent>
	<cfif smallScreen>
	<tr valign="middle">
		<td class="#thisContentClass#" colspan="2"><span class="apPostToLabel">Social media:</span></td>
	</tr>
	<tr>
		<td class="#thisContentClass#" colspan="2">#peTiles#</td>
	</tr>
	<cfelse>
	<tr valign="middle">
		<td align="right" valign="top" class="#thisContentClass# apPostToLabelCell" style="width: 10%"><span class="apPostToLabel">Social media:</span></td>
		<td align="left" class="#thisContentClass#">#peTiles#</td>
	</tr>
	</cfif>
</cfoutput>
<style>
	/* One row: the tiles (each as wide as its name, at least 11em), then the note, centred beside them. When the row is full the
	   note goes under the tiles. 95% wide, like Categories and Tags above. */
	#apPostTo { display: flex; flex-wrap: wrap; align-items: center; gap: 10px; max-width: 95%; margin-bottom: 6px; }
	#apPostTo .shareNetworkTile { flex: 0 1 auto; min-width: min(11em, 100%); box-sizing: border-box; }
	#apPostTo .apPostToHint { flex: 1 1 14em; margin: 0; }
	/* Phones and tablets: a tile per line, the note under them. */
	#apPostTo.apSmall .shareNetworkTile, #apPostTo.apSmall .apPostToHint { flex: 1 1 100%; }
	#apPostTo .shareNetworkTile label { white-space: nowrap; overflow: hidden; text-overflow: ellipsis; min-width: 0; }
	#apPostTo .apSentTag { margin-left: auto; font-size: .85em; opacity: .8; white-space: nowrap; }
	#apPostTo .apSent label { cursor: default; opacity: .8; }
	/* A tile too narrow for its name and the word Sent shows only the check (its title says Sent); fitSent below decides. */
	#apPostTo .apSentTight .apSentWord { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }
	/* The label lines up with the names in the first row of tiles (alignLabel below fine-tunes it). */
	td.apPostToLabelCell { padding-top: 19px; }
	.apPostToHint a { display: inline-block; margin-left: 4px; white-space: nowrap; }
</style>
<script>
(function () {
	var box = $("#apPostTo");
	var networks = <cfoutput>#peNetworksJson#</cfoutput>;
	var isPage = <cfoutput>#postEditorPost.isPage ? "true" : "false"#</cfoutput>;
	var released = <cfoutput>#postEditorPost.released ? "true" : "false"#</cfoutput>;
	var paused = <cfoutput>#peState.paused ? "true" : "false"#</cfoutput>;
	var startCategories = "<cfoutput>#encodeForJavaScript(postEditorPost.categoryIds)#</cfoutput>";
	var startTags = "<cfoutput>#encodeForJavaScript(postEditorPost.tagIds ?: "")#</cfoutput>";
	// Picked by the author (saved before, or changed here): the rules no longer move the ticks.
	var chosen = <cfoutput>#peState.picks.chosen ? "true" : "false"#</cfoutput>;
	var lastTerms = null;

	function idsOf(box, start, field) {
		var picker = $(box).data("kendoMultiSelect");
		var ids = picker ? picker.value() : start.split(",");
		return $.grep($.map(ids, function (id) { return String(id !== null && typeof id === "object" ? id[field] : id); }), function (id) { return id !== "" && id !== "undefined"; });
	}
	function categories() { return idsOf("#postCategories", startCategories, "CategoryId"); }
	function tags() { return isPage ? [] : idsOf("#postTags", startTags, "TagId"); }
	function terms() { return categories().join(",") + "|" + tags().join(","); }
	// Whether a network's rule takes a post with these categories and tags: with neither picked, every post; otherwise at least one of
	// its categories or one of its tags. A page has neither.
	function takes(net, cats, tagIds) {
		var rule = $.map(net.categories || [], function (id) { return String(id); });
		var tagRule = $.map(net.tags || [], function (id) { return String(id); });
		var i;
		if (!rule.length && !tagRule.length) { return true; }
		if (isPage) { return false; }
		for (i = 0; i < cats.length; i++) { if (rule.indexOf(cats[i]) >= 0) { return true; } }
		for (i = 0; i < tagIds.length; i++) { if (tagRule.indexOf(tagIds[i]) >= 0) { return true; } }
		return false;
	}
	function tell() {
		var words;
		if (paused) {
			words = "Posting is paused (Integrations, Post to social media), so nothing goes for now.";
		} else if (released) {
			words = "This post is live already, so it isn't sent by itself again. Send a post now (in Integrations) starts with these ticked.";
		} else if (chosen) {
			words = "Your own picks for this post. It goes to these when it goes live.";
		} else {
			words = "Ticked from your rules (categories and tags). It goes to these when it goes live; change them for this post if you like.";
		}
		$("#apPostToWhy").text(words);
		$("#apPostToReset").toggle(chosen);
	}
	function useRules() {
		var cats = categories(), tagIds = tags();
		lastTerms = terms();
		$.each(networks, function (i, net) {
			var tick = $("#apPick_" + net.key);
			if (!tick.prop("disabled")) { tick.prop("checked", takes(net, cats, tagIds)); }
		});
	}

	box.on("change", ".apPick", function () { chosen = true; tell(); });
	$("#apPostToReset").on("click", function (e) { e.preventDefault(); chosen = false; useRules(); tell(); });
	// The Categories and Tags boxes: follow them while the author hasn't picked (their change events, and a light check for changes
	// made by script, such as a category or tag added with "Add new item").
	function follow() { if (!chosen && terms() !== lastTerms) { useRules(); } }
	$.each(["#postCategories", "#postTags"], function (i, which) {
		var tries = 0;
		(function bind() {
			var picker = $(which).data("kendoMultiSelect");
			if (picker) { picker.bind("change", function () { setTimeout(follow, 0); }); } else if (tries++ < 50 && $(which).length) { setTimeout(bind, 200); }
		})();
	});
	// The Sent tiles keep the word Sent while every name fits beside it; when one would be cut off, they all show only the check
	// (all alike, so the row looks even).
	function fitSent() {
		var tiles = box.find(".apSent"), tight = false;
		if (!tiles.length || !box[0].clientWidth) { return; }
		tiles.removeClass("apSentTight").find("label").each(function () {
			if (this.scrollWidth > this.clientWidth + 1) { tight = true; }
		});
		tiles.toggleClass("apSentTight", tight);
	}
	// "Social media:" lines up with the middle of the first row of tiles (the note beside them can make the row taller).
	function alignLabel() {
		var cell = $("td.apPostToLabelCell"), label = cell.find(".apPostToLabel")[0], tile = box.find(".apPostTile")[0];
		if (!label || !tile || !tile.offsetHeight) { return; }
		var t = tile.getBoundingClientRect(), l = label.getBoundingClientRect();
		var shift = Math.round((t.top + t.height / 2) - (l.top + l.height / 2));
		if (Math.abs(shift) > 1) { cell.css("padding-top", Math.max(0, parseFloat(cell.css("padding-top")) + shift) + "px"); }
	}
	var watch = setInterval(function () {
		if (!document.body.contains(box[0])) { clearInterval(watch); return; }
		follow();
		fitSent();
		alignLabel();
	}, 700);
	fitSent();
	alignLabel();
	if (!chosen) { useRules(); }
	tell();

	window.galaxiePostEditorBeforeSave = window.galaxiePostEditorBeforeSave || [];
	window.galaxiePostEditorBeforeSave.push(function (postId) {
		var picks = box.find(".apPick:checked:not(:disabled)").map(function () { return this.value; }).get();
		return jQuery.post("<cfoutput>#application.baseUrl#</cfoutput>/api/Plugins.cfc?method=postEditorAction", {
			csrfToken: "<cfoutput>#csrfToken#</cfoutput>", name: "<cfoutput>#encodeForJavaScript(plugin.getName())#</cfoutput>", action: "savePicks",
			data: JSON.stringify({ postId: postId, chosen: chosen, networks: picks })
		});
	});
})();
</script>
</cfif>
