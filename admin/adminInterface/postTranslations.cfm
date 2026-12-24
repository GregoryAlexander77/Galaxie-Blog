<!--- The post's language and its translations, in Edit Post (5.35, multi-language step 4). Included by postDetail.cfm under the title,
only on a blog with more than one language (Languages window). A language that isn't shown to readers yet is marked hidden: its
translations can be made and released, and nobody sees them until the language is shown. One chip per language: the post's own language, each translation
(click to open it) and, for a language it isn't in yet, Translate, which makes a new unreleased post in that language with this one's
text to start from, its categories, tags, hero and settings (models/Translations.cfc makeTranslation), and opens it. A released
translation sends no email to subscribers. Needs getPost, thisContentClass, smallScreen and csrfToken from postDetail.cfm. --->
<cfscript>
	ptTranslations = application.blog.getTranslations();
	ptPostId = val(getPost[1]["PostId"]);
	ptSiblings = ptTranslations.getSiblings(ptPostId, false);
	ptLanguages = ptTranslations.getLanguages(false);
	ptOwnCode = ptTranslations.getPostLanguage(ptPostId);
	ptOwn = len(ptOwnCode) ? ptTranslations.findLanguage(ptOwnCode, false) : ptTranslations.getMain();
	ptChips = [];
	for (ptLanguage in ptLanguages) {
		ptChip = { code: ptLanguage.code, name: ptLanguage.name, hidden: not ptLanguage.active, postId: 0, state: "missing", own: false };
		for (ptSibling in ptSiblings) {
			if (ptSibling.language eq ptLanguage.code or (ptSibling.isMain and ptLanguage.isMain)) {
				ptChip.postId = ptSibling.postId;
				ptChip.state = ptSibling.removed ? "removed" : (ptSibling.released ? "released" : "draft");
				ptChip.own = ptSibling.postId eq ptPostId;
			}
		}
		if (ptChip.postId eq 0 and ptLanguage.code eq (structIsEmpty(ptOwn) ? "" : ptOwn.code)) {
			ptChip.postId = ptPostId;
			ptChip.own = true;
			ptChip.state = getPost[1]["Released"] ? "released" : "draft";
		}
		arrayAppend(ptChips, ptChip);
	}
	ptAnyHidden = ptTranslations.hasHidden();
	// Versions in a language that was removed from the Languages window: readers don't see them, and here they can be opened (and deleted).
	ptAnyRemoved = false;
	for (ptSibling in ptSiblings) {
		if (not ptSibling.isMain and structIsEmpty(ptTranslations.findLanguage(ptSibling.language, false))) {
			ptAnyRemoved = true;
			arrayAppend(ptChips, { code: ptSibling.language, name: ptSibling.language & " (not in your languages)", hidden: false, postId: ptSibling.postId,
				state: ptSibling.removed ? "removed" : (ptSibling.released ? "released" : "draft"), own: ptSibling.postId eq ptPostId });
		}
	}
	ptStateText = { released: "released", draft: "draft", removed: "removed", missing: "not translated" };
</cfscript>
<cfsavecontent variable="ptChipsHtml"><cfoutput>
	<span id="postTranslations" style="display: inline-flex; flex-wrap: wrap; gap: 6px; align-items: center;">
	<cfloop array="#ptChips#" index="ptChip">
		<cfif ptChip.own>
			<span class="k-button k-primary normalFontWeight" style="cursor: default;" title="This post's language (#encodeForHtmlAttribute(ptStateText[ptChip.state])#)">#encodeForHtml(ptChip.name)#<cfif ptChip.hidden> (hidden)</cfif></span>
		<cfelseif ptChip.postId gt 0>
			<button type="button" class="k-button normalFontWeight" onClick="createAdminInterfaceWindow(6, #ptChip.postId#)" title="Open the #encodeForHtmlAttribute(ptChip.name)# version (#encodeForHtmlAttribute(ptStateText[ptChip.state])#)">#encodeForHtml(ptChip.name)# <span class="k-form-hint" style="display: inline; margin: 0;">(#encodeForHtml(ptStateText[ptChip.state])#<cfif ptChip.hidden>, hidden</cfif>)</span></button>
		<cfelse>
			<button type="button" class="k-button normalFontWeight galaxieMakeTranslation" data-language="#encodeForHtmlAttribute(ptChip.code)#" title="Make a #encodeForHtmlAttribute(ptChip.name)# version of this post">+ #encodeForHtml(ptChip.name)#<cfif ptChip.hidden> <span class="k-form-hint" style="display: inline; margin: 0;">(hidden)</span></cfif></button>
		</cfif>
	</cfloop>
	</span>
	<div id="postTranslationsStatus" class="k-form-hint" style="margin-top: 4px;">Each language is a post of its own, with its own address, title and text. A new one starts unreleased with this post's text to translate. Releasing a translation sends no email to subscribers.<cfif ptAnyHidden and arrayLen(ptLanguages) gt arrayLen(ptTranslations.getLanguages())> Readers don't see a hidden language, even its released posts, until you check Shown in the Languages window.</cfif><cfif ptAnyRemoved> A version in a language that isn't in your languages stays out of sight until you add that language again in the Languages window.</cfif></div>
</cfoutput></cfsavecontent>
<cfif smallScreen>
	<tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2"><label>Language:</label></td>
	</tr>
	<tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2"><cfoutput>#ptChipsHtml#</cfoutput></td>
	</tr>
<cfelse>
	<tr valign="middle" height="35">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 10%"><label>Language:</label></td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>"><cfoutput>#ptChipsHtml#</cfoutput></td>
	</tr>
</cfif>
<script>
$(function () {
	$("#postTranslations").on("click", ".galaxieMakeTranslation", function () {
		var button = $(this), status = $("#postTranslationsStatus");
		button.prop("disabled", true);
		status.text("Making the translation...");
		jQuery.ajax({
			type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=makeTranslation", dataType: "json",
			data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", postId: <cfoutput>#ptPostId#</cfoutput>, language: button.data("language") },
			success: function (response) {
				if (typeof response === "string") { try { response = JSON.parse(response); } catch (e) {} }
				if (!response || !response.success) {
					button.prop("disabled", false);
					status.text((response && response.errorMessage) || "The translation could not be made.");
					return;
				}
				status.text("Made. Opening it...");
				createAdminInterfaceWindow(6, response.postId);
			},
			error: function () {
				button.prop("disabled", false);
				status.text("The translation could not be made. Check your connection and try again.");
			}
		});
	});
});
</script>
