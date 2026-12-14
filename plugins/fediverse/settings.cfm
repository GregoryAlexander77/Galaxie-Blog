<!--- Fediverse (ActivityPub): its card in Integrations (window 133), below Post to social media (2026-12-13). Like the auto-post plugin's
settings.cfm, it writes table rows only (in a tbody, #fvSettings), each section's <tr> with a data-ig name for Integrations' recolor().
It finds plugin (this plugin's PluginContext) and csrfToken, and talks to Plugin.cfc adminAction through api/Plugins.cfc pluginAction. --->
<cfif not structKeyExists(variables, "plugin") or not isObject(variables.plugin)><cfexit method="exitTemplate"></cfif>
<cfsilent>
<cfscript>
	fvInstance = application.blog.plugins.getSettingsInstance(plugin.getName());
	fvInstance.setPlugin(plugin);
	fvStatus = fvInstance.getStatus();
	fvFollowers = fvInstance.getFollowers(50);
	fvDeliveries = fvInstance.getDeliveries(15);
	fvPosts = fvInstance.getRecentPostsWithCounts(10);
	fvClass = HtmlUtilsObj.getKendoClass('');
	fvSet = {};
	for (fvName in ["displayName", "summary", "avatarUrl", "headerUrl", "trusted", "blocked", "paused", "pages", "replies", "delayMinutes"]) {
		fvSet[fvName] = plugin.getSetting(fvName, fvName eq "replies" ? "1" : (fvName eq "delayMinutes" ? "2" : ""));
	}
	fvProfile = plugin.getProfile();
	fvKinds = { "Create": "New post", "Update": "Update", "Delete": "Removal", "Accept": "Accepted a follow", "Reply": "Your reply", "Profile": "Profile" };
</cfscript>
</cfsilent>
<style>
	/* The handle at the text's own size and weight, in a soft box, centred with Copy beside it (owner, 2026-12-14: "this text is still too big"). */
	#fvSettings .fvHandleLine { display: flex; flex-wrap: wrap; align-items: center; gap: 6px 8px; }
	#fvSettings .fvHandle { display: inline-block; font: inherit; font-weight: normal; line-height: 1.4; word-break: break-all; padding: 2px 8px; border: 1px solid rgba(128,128,128,.45); border-radius: 4px; background-image: linear-gradient(rgba(128,128,128,.06), rgba(128,128,128,.06)); }
	#fvSettings .fvPicture { display: flex; gap: 6px; align-items: center; }
	#fvSettings .fvPicture input[type=text] { flex: 1; min-width: 0; }
	#fvSettings .fvPicture img { width: 34px; height: 34px; object-fit: cover; border-radius: 4px; border: 1px solid rgba(128,128,128,.45); }
	#fvSettings .fvRow { margin: 0 0 10px; max-width: 95%; }
	#fvSettings .fvRow label { display: block; margin-bottom: 2px; }
	#fvSettings .fvRow input[type=text], #fvSettings .fvRow textarea { width: 100%; box-sizing: border-box; }
	#fvSettings .fvGrid { display: grid; grid-template-columns: repeat(auto-fill, minmax(300px, 1fr)); gap: 0 18px; }
	#fvSettings .fvButtons { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 8px; }
	#fvSettings .fvChecks li { margin: 4px 0; }
	#fvSettings .fvChecks .fvOk { color: #2e8540; } #fvSettings .fvChecks .fvNo { color: #c0392b; }
	#fvSettings table.fvList { width: 100%; border-collapse: collapse; }
	#fvSettings table.fvList td, #fvSettings table.fvList th { padding: 4px 6px; border-top: 1px solid rgba(128,128,128,.25); text-align: left; vertical-align: top; }
	#fvSettings table.fvList td.fvText { word-break: break-word; }
	#fvSettings .fvOption { display: grid; grid-template-columns: auto 1fr; column-gap: 8px; row-gap: 2px; align-items: start; max-width: 95%; margin: 0 0 12px; }
	#fvSettings .fvOption .k-form-hint { grid-column: 2; margin: 0; }
	#fvSettings .fvResult blockquote { margin: 10px 0 0; }
</style>
<cfoutput>
<tbody id="fvSettings">
	<tr data-ig="fedi"><td colspan="2" class="#fvClass#">
		<h4 class="adminBlockHeading">Fediverse</h4>
		<p>People on Mastodon and the rest of the fediverse can follow the blog as an account. New public posts reach their feed a couple
		of minutes after they go live, and their replies come back as comments. <a href="#fvStatus.helpUrl#" target="_blank" rel="noopener">Learn more</a></p>
		<p class="fvHandleLine"><span>The blog's handle:</span> <span class="fvHandle">#encodeForHtml(fvStatus.handle)#</span>
		<button type="button" class="k-button normalFontWeight" id="fvCopy" title="Copy the handle">Copy</button></p>
		<p>#fvStatus.followers# follower<cfif fvStatus.followers neq 1>s</cfif><cfif fvStatus.queued> &middot; #fvStatus.queued# message<cfif fvStatus.queued neq 1>s</cfif> waiting to be sent</cfif>.</p>
		<div class="fvButtons igEndButtons">
			<button type="button" class="k-button normalFontWeight" id="fvCheck" title="Check what other servers see">Check my setup</button>
			<button type="button" class="k-button normalFontWeight" id="fvRun" title="Send what is waiting now">Send what's waiting</button>
		</div>
		<div class="fvResult" id="fvCheckResult"></div>
	</td></tr>
	<cfset fvClass = HtmlUtilsObj.getKendoClass(fvClass)>
	<tr data-ig="fediopts"><td colspan="2" class="#fvClass#">
		<h4 class="adminBlockHeading">The blog's fediverse profile</h4>
		<div class="fvGrid">
			<div class="fvRow">
				<label for="fvUsername">Name in the handle</label>
				<input type="text" class="k-textbox" id="fvUsername" maxlength="30" value="#encodeForHtmlAttribute(fvStatus.username)#"<cfif fvStatus.followers> disabled title="The blog has followers: changing the handle would lose them."</cfif>>
			</div>
			<div class="fvRow">
				<label for="fvDomain">Domain in the handle</label>
				<input type="text" class="k-textbox" id="fvDomain" maxlength="100" value="#encodeForHtmlAttribute(fvStatus.domain)#"<cfif fvStatus.followers> disabled title="The blog has followers: changing the handle would lose them."</cfif>>
			</div>
			<div class="fvRow">
				<label for="fvDisplayName">Display name</label>
				<input type="text" class="k-textbox" id="fvDisplayName" maxlength="100" value="#encodeForHtmlAttribute(fvSet.displayName)#" placeholder="#encodeForHtmlAttribute(fvProfile.name)#">
			</div>
			<div class="fvRow">
				<label for="fvAvatarUrl">Profile picture (address)</label>
				<div class="fvPicture"><input type="text" class="k-textbox" id="fvAvatarUrl" maxlength="500" value="#encodeForHtmlAttribute(fvSet.avatarUrl)#" placeholder="https://... a square picture, 400 by 400">
				<button type="button" class="k-button normalFontWeight fvUpload" data-which="avatar" data-for="fvAvatarUrl" data-width="400" data-height="400" title="Upload a picture; it is cut to a 400 by 400 square">Upload</button></div>
			</div>
			<div class="fvRow">
				<label for="fvHeaderUrl">Header picture (address)</label>
				<div class="fvPicture"><input type="text" class="k-textbox" id="fvHeaderUrl" maxlength="500" value="#encodeForHtmlAttribute(fvSet.headerUrl)#" placeholder="https://... a wide picture, 1500 by 500">
				<button type="button" class="k-button normalFontWeight fvUpload" data-which="header" data-for="fvHeaderUrl" data-width="1500" data-height="500" title="Upload a picture; it is cut to 1500 by 500">Upload</button></div>
			</div>
		</div>
		<div class="fvRow">
			<label for="fvSummary">Bio</label>
			<textarea class="k-textbox" id="fvSummary" rows="2" maxlength="500" placeholder="#encodeForHtmlAttribute(fvProfile.description)#">#encodeForHtml(fvSet.summary)#</textarea>
		</div>
		<p class="k-form-hint">The name and domain make the handle. Once the blog has followers they can't change, as followers' servers keep it.
		A new name, bio or picture is sent to the followers' servers when you save.</p>
		<h4 class="adminBlockHeading" style="margin-top: 14px">What to send, and replies</h4>
		<div class="fvOption"><input type="checkbox" class="k-checkbox" id="fvPaused"<cfif fvSet.paused eq "1"> checked</cfif>><label for="fvPaused">Pause sending</label>
			<span class="k-form-hint">New posts wait; nothing is sent until you turn this off. Followers and replies still work.</span></div>
		<div class="fvOption"><input type="checkbox" class="k-checkbox" id="fvPages"<cfif fvSet.pages eq "1"> checked</cfif>><label for="fvPages">Pages too</label>
			<span class="k-form-hint">Off: only blog posts are sent. Members-only posts are never sent.</span></div>
		<div class="fvOption"><input type="checkbox" class="k-checkbox" id="fvReplies"<cfif fvSet.replies eq "1"> checked</cfif>><label for="fvReplies">Show replies as comments</label>
			<span class="k-form-hint">A reply to one of the blog's posts becomes a comment. It waits for your approval, unless the account is on the list below.</span></div>
		<div class="fvRow" style="max-width: 300px">
			<label for="fvDelay">Wait before sending a new post (minutes)</label>
			<input type="text" class="k-textbox" id="fvDelay" maxlength="2" value="#encodeForHtmlAttribute(fvSet.delayMinutes)#">
			<span class="k-form-hint">So a quick fix after you publish goes out with it. 0 sends at the next minute.</span>
		</div>
		<div class="fvGrid">
			<div class="fvRow">
				<label for="fvTrusted">Trusted fediverse accounts</label>
				<textarea class="k-textbox" id="fvTrusted" rows="4" placeholder="@someone@mastodon.social">#encodeForHtml(fvSet.trusted)#</textarea>
				<span class="k-form-hint">One a line. Their replies show straight away.</span>
			</div>
			<div class="fvRow">
				<label for="fvBlocked">Blocked accounts and servers</label>
				<textarea class="k-textbox" id="fvBlocked" rows="4" placeholder="@someone@example.social or example.social">#encodeForHtml(fvSet.blocked)#</textarea>
				<span class="k-form-hint">One a line. Nothing from them is taken: no follows, replies or likes.</span>
			</div>
		</div>
		<div class="fvButtons igEndButtons"><button type="button" class="k-button k-primary normalFontWeight" id="fvSave">Save</button></div>
		<div class="fvResult" id="fvSaveResult"></div>
	</td></tr>
	<cfset fvClass = HtmlUtilsObj.getKendoClass(fvClass)>
	<tr data-ig="fediposts"><td colspan="2" class="#fvClass#">
		<h4 class="adminBlockHeading">Recent posts</h4>
		<cfif arrayLen(fvPosts)>
		<table class="fvList">
			<tr><th>Post</th><th>Sent</th><th>Replies</th><th>Likes</th><th>Boosts</th><th></th></tr>
			<cfloop array="#fvPosts#" index="fvPost">
			<tr>
				<td class="fvText"><a href="#encodeForHtmlAttribute(fvPost.url)#" target="_blank" rel="noopener">#encodeForHtml(fvPost.title)#</a></td>
				<td><cfif fvPost.membersOnly>Members only<cfelseif fvPost.status eq "sent">Yes<cfelseif fvPost.status eq "pending">Soon<cfelse>No</cfif></td>
				<td>#fvPost.replies#</td><td>#fvPost.likes#</td><td>#fvPost.boosts#</td>
				<td><cfif not fvPost.membersOnly><button type="button" class="k-button normalFontWeight fvSend" data-post="#fvPost.id#" data-again="#fvPost.status eq 'sent' ? 'true' : 'false'#"><cfif fvPost.status eq "sent">Send again<cfelse>Send now</cfif></button></cfif></td>
			</tr>
			</cfloop>
		</table>
		<cfelse>
		<p class="k-form-hint">No posts yet.</p>
		</cfif>
		<div class="fvResult" id="fvSendResult"></div>
	</td></tr>
	<cfset fvClass = HtmlUtilsObj.getKendoClass(fvClass)>
	<tr data-ig="fedihist"><td colspan="2" class="#fvClass#">
		<h4 class="adminBlockHeading">Followers</h4>
		<cfif arrayLen(fvFollowers)>
		<table class="fvList">
			<cfloop array="#fvFollowers#" index="fvFollower">
			<tr>
				<td class="fvText"><a href="#encodeForHtmlAttribute(len(fvFollower.url ?: '') ? fvFollower.url : fvFollower._key)#" target="_blank" rel="noopener">#encodeForHtml(fvFollower.handle ?: fvFollower._key)#</a><cfif len(fvFollower.name ?: '')> #encodeForHtml(fvFollower.name)#</cfif></td>
				<td style="white-space: nowrap">#dateFormat(fvFollower._created, "mmm d, yyyy")#</td>
				<td><button type="button" class="k-button normalFontWeight fvRemove" data-actor="#encodeForHtmlAttribute(fvFollower._key)#">Remove</button></td>
			</tr>
			</cfloop>
		</table>
		<cfif fvStatus.followers gt arrayLen(fvFollowers)><p class="k-form-hint">The newest #arrayLen(fvFollowers)# of #fvStatus.followers#.</p></cfif>
		<cfelse>
		<p class="k-form-hint">No one yet. Search for #encodeForHtml(fvStatus.handle)# on Mastodon to follow the blog yourself.</p>
		</cfif>
		<h4 class="adminBlockHeading" style="margin-top: 14px">Last messages sent</h4>
		<cfif arrayLen(fvDeliveries)>
		<table class="fvList">
			<cfloop array="#fvDeliveries#" index="fvItem">
			<tr>
				<td style="white-space: nowrap">#dateTimeFormat(fvItem._updated, "mmm d, h:nn tt")#</td>
				<td>#encodeForHtml(fvKinds[fvItem.kind ?: ""] ?: (fvItem.kind ?: ""))#</td>
				<td class="fvText">#encodeForHtml(fvItem._ref2)#</td>
				<td><cfif fvItem._ref1 eq "sent">Sent<cfelseif fvItem._ref1 eq "queued">Waiting (try #fvItem._attempts + 1#)<cfelse>Gave up</cfif><cfif len(fvItem.code ?: "") and fvItem._ref1 neq "sent"> &middot; #encodeForHtml(fvItem.code)# #encodeForHtml(left(fvItem.answer ?: "", 120))#</cfif></td>
			</tr>
			</cfloop>
		</table>
		<cfelse>
		<p class="k-form-hint">Nothing yet.</p>
		</cfif>
	</td></tr>
</tbody>
</cfoutput>
<script>
(function () {
	var box = $("#fvSettings");
	function send(action, data, done) {
		jQuery.post("<cfoutput>#application.baseUrl#</cfoutput>/api/Plugins.cfc?method=pluginAction", {
			csrfToken: "<cfoutput>#csrfToken#</cfoutput>", name: "fediverse", action: action, data: JSON.stringify(data || {})
		}, function (r) {
			if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = {}; } }
			done(r || {});
		}).fail(function () { done({ success: false, message: "The server didn't answer. Please try again." }); });
	}
	function show(where, ok, message) {
		$(where).empty().append($("<blockquote></blockquote>").addClass(ok ? "k-notification-success" : "k-notification-error").append($("<p></p>").text(message || (ok ? "Done." : "Please try again."))));
	}
	function busy(button, on, text) {
		if (on) { button.data("words", button.text()).text(text || button.text()); } else if (button.data("words")) { button.text(button.data("words")); }
		button.prop("disabled", on);
	}
	// Upload (2026-12-13, owner): the picture is cut to the size Mastodon shows (centered) and made a JPEG here in the browser, then
	// saved by the plugin (adminAction "upload"), which answers with its address for the field.
	box.on("click", ".fvUpload", function () {
		var button = $(this);
		var picker = $('<input type="file" accept="image/jpeg,image/png,image/webp,image/gif" style="display:none">').appendTo(box);
		picker.on("change", function () {
			var file = this.files && this.files[0];
			picker.remove();
			if (!file) { return; }
			if (!/^image\//.test(file.type) || file.size > 10 * 1024 * 1024) { show("#fvSaveResult", false, "Choose a JPEG, PNG, WebP or GIF picture under 10 MB."); return; }
			var reader = new FileReader();
			reader.onload = function () {
				var img = new Image();
				img.onload = function () {
					var w = +button.data("width"), h = +button.data("height");
					var scale = Math.max(w / img.width, h / img.height);
					var sw = w / scale, sh = h / scale;
					var canvas = document.createElement("canvas");
					canvas.width = w; canvas.height = h;
					var ctx = canvas.getContext("2d");
					ctx.fillStyle = "#ffffff"; ctx.fillRect(0, 0, w, h);
					ctx.drawImage(img, (img.width - sw) / 2, (img.height - sh) / 2, sw, sh, 0, 0, w, h);
					busy(button, true, "Uploading...");
					send("upload", { which: button.data("which"), image: canvas.toDataURL("image/jpeg", 0.88) }, function (r) {
						busy(button, false);
						if (r.success && r.url) { $("#" + button.data("for")).val(r.url); }
						show("#fvSaveResult", r.success, r.message);
					});
				};
				img.onerror = function () { show("#fvSaveResult", false, "That picture couldn't be read."); };
				img.src = reader.result;
			};
			reader.readAsDataURL(file);
		});
		picker.trigger("click");
	});
	$("#fvCopy").on("click", function () {
		var handle = box.find(".fvHandle").text();
		try { navigator.clipboard.writeText(handle); galaxieNotify("Copied", handle, "info"); } catch (e) {}
	});
	$("#fvCheck").on("click", function () {
		var button = $(this);
		busy(button, true, "Checking...");
		send("check", {}, function (r) {
			busy(button, false);
			if (!r.success) { show("#fvCheckResult", false, r.message); return; }
			var allOk = true, list = $('<ul class="fvChecks"></ul>');
			$.each(r.checks || [], function (i, c) {
				allOk = allOk && c.ok;
				list.append($("<li></li>").append($("<span></span>").addClass(c.ok ? "fvOk" : "fvNo").text(c.ok ? "Yes: " : "No: "), $("<strong></strong>").text(c.label), c.detail ? $('<div class="k-form-hint"></div>').text(c.detail) : ""));
			});
			$("#fvCheckResult").empty().append($("<blockquote></blockquote>").addClass(allOk ? "k-notification-success" : "k-notification-warning").append($("<p></p>").text(allOk ? "Other servers can find and follow the blog." : "Something needs fixing before other servers can follow the blog:"), list));
		});
	});
	$("#fvRun").on("click", function () {
		var button = $(this);
		busy(button, true, "Sending...");
		send("run", {}, function (r) { busy(button, false); show("#fvCheckResult", r.success, r.message); });
	});
	$("#fvSave").on("click", function () {
		var button = $(this), data = {
			displayName: $("#fvDisplayName").val(), summary: $("#fvSummary").val(), avatarUrl: $("#fvAvatarUrl").val(), headerUrl: $("#fvHeaderUrl").val(),
			trusted: $("#fvTrusted").val(), blocked: $("#fvBlocked").val(), paused: $("#fvPaused").prop("checked"), pages: $("#fvPages").prop("checked"),
			replies: $("#fvReplies").prop("checked"), delayMinutes: $("#fvDelay").val()
		};
		if (!$("#fvUsername").prop("disabled")) { data.username = $("#fvUsername").val(); data.domain = $("#fvDomain").val(); }
		busy(button, true, "Saving...");
		send("save", data, function (r) {
			busy(button, false);
			show("#fvSaveResult", r.success, r.message);
			if (r.success) { galaxieNotify("Fediverse", r.message || "Saved.", "info"); }
		});
	});
	box.on("click", ".fvSend", function () {
		var button = $(this);
		busy(button, true, "Sending...");
		send("send", { postId: button.data("post"), again: button.data("again") === true || button.data("again") === "true" }, function (r) {
			busy(button, false);
			show("#fvSendResult", r.success, r.message);
		});
	});
	box.on("click", ".fvRemove", function () {
		var button = $(this);
		busy(button, true, "Removing...");
		send("removeFollower", { actor: button.data("actor") }, function (r) {
			if (r.success) { button.closest("tr").remove(); } else { busy(button, false); alert2("Fediverse", r.message); }
		});
	});
})();
</script>
