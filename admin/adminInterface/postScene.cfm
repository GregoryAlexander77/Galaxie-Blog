<!--- A post's Scene (window 108, 2026-10-19, Galaxie 5), opened with the Scene button in the post editor:
createAdminInterfaceWindow(108, postId). Picks the scene shown at the top of the post's own page; Remove the scene (only when the
post has one, owner 2026-10-20) takes it off. Saving changes only
the <galaxieScene> line of the post's header (Scenes.cfc setPostScene, through ProxyController.cfc setPostScene). At the top, Make a
new scene (the Scene wizard, 121) or Use a scene you've made (the cards and Save) (2026-11-16, owner). Edit this scene opens the Scene
editor (107); when it saves, this window reloads with that scene picked. --->
<cfset postSceneId = val(URL.optArgs)>
<cfset postSceneScenes = application.blog.getScenes()>
<cfset postSceneCurrent = postSceneScenes.getPostScene(postSceneId)>
<cfset postSceneList = postSceneScenes.listScenes()>
<!--- Scrolling scenes only (11-07, owner): a moving hero belongs to its own post, so it isn't offered for another one. --->
<cfset postSceneList = queryFilter(postSceneList, function (row) { return not reFindNoCase("^post-hero-[0-9]+$", row.Alias); })>
<!--- Each scene with its own data, for the cards. Put together as text so the keys keep their case on Adobe ColdFusion. --->
<cfset postSceneParts = []>
<cfloop query="postSceneList">
	<cfset thisJson = postSceneScenes.getSceneJson(postSceneList.Alias, false)>
	<cfset arrayAppend(postSceneParts, '{"id":' & postSceneList.SceneId & ',"name":' & serializeJSON(toString(postSceneList.Name)) & ',"alias":' & serializeJSON(toString(postSceneList.Alias))
		& ',"active":' & (postSceneList.Active eq 1 ? 'true' : 'false') & ',"json":' & (isJSON(thisJson) ? thisJson : '{}') & '}')>
</cfloop>
<!--- Nothing in the data can end the script ("</") or open an HTML comment in it ("<!--"). --->
<cfset postSceneJson = replace(replace("[" & arrayToList(postSceneParts, ",") & "]", "</", "<\/", "all"), "<!--", "<\!--", "all")>

<!--- The card styles and thumbnails, shared with the Scene editor's gallery. --->
<cfinclude template="sceneCards.cfm">

<script>
$(document).ready(function () {
	var postId = <cfoutput>#postSceneId#</cfoutput>;
	var scenes = <cfoutput>#postSceneJson#</cfoutput>;
	var baseUrl = "<cfoutput>#jsStringFormat(application.baseUrl)#</cfoutput>";
	<!--- A scene just made or changed in the Scene editor from here is picked; otherwise the post's own scene. --->
	var current = "<cfoutput>#jsStringFormat(postSceneCurrent)#</cfoutput>";
	var picked = window.galaxiePostScenePick || current;
	window.galaxiePostScenePick = null;

	function sceneByAlias(alias) { for (var i = 0; i < scenes.length; i++) { if (scenes[i].alias === alias) { return scenes[i]; } } return null; }

	function render() {
		var cards = $("#postSceneCards").empty();
		$.each(scenes, function (i, sc) {
			var text = $('<div class="sceneCardText"></div>').append($('<strong></strong>').text(sc.name), $('<span></span>').text(sc.active ? "" : "Inactive: it won't show until it is made active."));
			var card = $('<button type="button" class="sceneCard"></button>').toggleClass("selected", sc.alias === picked).attr("aria-pressed", sc.alias === picked)
				.append(galaxieSceneCardThumb(sc.json, baseUrl), text);
			card.on("click", function () { picked = sc.alias; render(); });
			cards.append(card);
		});
		$("#postSceneEdit").toggle(!!sceneByAlias(picked) && mode() === "existing");
		<!--- Save waits for a pick; Remove shows only when the post has a scene now. A moving hero uses the same header line, but it isn't a scene to remove here (2026-11-08). --->
		$("#postSceneSave").prop("disabled", !sceneByAlias(picked)).toggleClass("k-state-disabled", !sceneByAlias(picked));
		$("#postSceneRemove").toggle(!!current && !/^post-hero-[0-9]+$/i.test(current));
	}

	<!--- New or existing (2026-11-16, owner: "pick a scene" had no Next, and New scene was a small button at the bottom). Making a new
	scene only shows the wizard button; using one you've made shows the cards and Save. --->
	function mode() { return $("input[name=postSceneMode]:checked").val(); }
	function showMode() {
		var existing = mode() === "existing";
		$(".postSceneExisting").toggle(existing);
		$(".postSceneNewBlock").toggle(!existing);
		$("#postSceneSave").toggle(existing);
		$("#postSceneNew").toggle(!existing);
		render();
	}
	$("input[name=postSceneMode]").on("change", showMode);

	function reloadWithPick(alias) {
		window.galaxiePostScenePick = alias;
		try { $("#postSceneWindow").data("kendoWindow").refresh(); } catch (e) {}
	}
	<!--- The Scene editor announces each save; this window then lists that scene and picks it. --->
	$(document).off("galaxieSceneSaved.postScene").on("galaxieSceneSaved.postScene", function (event, saved) {
		if (!$("#postSceneWindow").length) { return; }
		<!--- The Scene wizard made a scene for this post and is putting it on the post (owner, 11-16): nothing is left to do here. --->
		if (saved && saved.forPostId && saved.forPostId === postId) { $("#postSceneWindow").kendoWindow("destroy"); return; }
		reloadWithPick(saved && saved.alias ? saved.alias : picked);
	});

	<!--- A new scene starts in the Scene wizard (11-06, owner), made for this post. --->
	$("#postSceneNew").on("click", function () { createAdminInterfaceWindow(121, "new:" + postId); });
	$("#postSceneEdit").on("click", function () { var sc = sceneByAlias(picked); if (sc) { createAdminInterfaceWindow(107, sc.id); } });

	$("#postSceneRemove").on("click", function () { galaxieConfirm("Remove the scene from this post?", "The scene itself is kept in Scenes.", function () { saveScene(""); }); });
	$("#postSceneSave").on("click", function () { if (sceneByAlias(picked)) { saveScene(picked); } });

	function saveScene(alias) {
		$("#postSceneSave, #postSceneRemove").prop("disabled", true);
		jQuery.ajax({
			type: "post",
			url: baseUrl + "/common/cfc/ProxyController.cfc?method=setPostScene",
			data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", postId: postId, alias: alias },
			dataType: "json",
			success: function (response) {
				$("#postSceneSave, #postSceneRemove").prop("disabled", false);
				if (typeof response === "string") { try { response = JSON.parse(response); } catch (e) {} }
				if (response && response.success) {
					var sc = sceneByAlias(alias);
					if (typeof galaxieHeroSummaryRefresh === "function") { galaxieHeroSummaryRefresh(); }
					$.when(kendo.ui.ExtAlertDialog.show({ title: "Saved", message: sc ? "The post shows " + $("<div/>").text(sc.name).html() + " at the top of its page." : "The scene was removed. The post shows its picture and text as usual.", icon: "k-ext-information" })).done(function () {
						$("#postSceneWindow").kendoWindow("destroy");
					});
				} else {
					$.when(kendo.ui.ExtAlertDialog.show({ title: "Could not save", message: (response && response.errorMessage) || "The scene could not be set.", icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }));
				}
			},
			error: function (jqXHR, textStatus, error) {
				$("#postSceneSave, #postSceneRemove").prop("disabled", false);
				if (jqXHR.status === 403) { createLoginWindow(); }
				else { $.when(kendo.ui.ExtAlertDialog.show({ title: "Error while saving", message: error, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })); }
			}
		});
	}

	showMode();
});
</script>

<!--- The same width, wide enough for the longest, so Save stands out (owner, 2026-11-08). --->
<style>
	#postSceneButtons .k-button { box-sizing: border-box; width: 190px; max-width: 100%; margin: 0 6px 6px 0; }
	#postSceneButtons #postSceneNew { width: auto; min-width: 190px; }
</style>

<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
<cfoutput>
<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<tr><td class="#blockClass#">A scene is shown at the top of this post's own page, above its text. Lists of posts still show the post's picture. Scenes look best with a modern theme and the sidebar hidden.</td></tr>
	<tr class="blockSpacer"><td class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td class="border #blockClass#"></td></tr>
	<!--- New or existing (2026-11-16, owner), like the Layout choice in Edit Post. It opens on the scenes you've made when there are
	any (or the post has one), else on making a new one. --->
	<cfset postSceneStartExisting = postSceneList.recordCount gt 0>
	<!--- Each choice in its own row, alternating, with a line between (owner, 11-16). --->
	<tr>
		<td class="#blockClass#">
			<label class="postTypeChoice" style="display: block; padding-left: 14px;"><input class="k-radio" type="radio" name="postSceneMode" value="new" <cfif not postSceneStartExisting>checked</cfif> /> <b>Make a new scene:</b> step by step, with a look, your words, the motion and a cover</label>
		</td>
	</tr>
	<!--- Between blocks: a spacer in this block's color, then the line in the next block's color (blogContentCss.cfm, adminBlocks). --->
	<tr class="blockSpacer"><td class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#">
			<label class="postTypeChoice" style="display: block; padding-left: 14px;"><input class="k-radio" type="radio" name="postSceneMode" value="existing" <cfif postSceneStartExisting>checked</cfif> <cfif not postSceneList.recordCount>disabled</cfif> /> <b>Use a scene you've made:</b> <cfif postSceneList.recordCount>pick one below<cfelse>you haven't made one yet</cfif></label>
		</td>
	</tr>
	<tr class="blockSpacer"><td class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td class="border #blockClass#"></td></tr>
	<tr class="postSceneNewBlock">
		<td class="#blockClass#">The Scene wizard makes the scene, puts it at the top of this post and, at the end, can make the post's cover from it.</td>
	</tr>
	<tr class="postSceneExisting"><td class="#blockClass#"><h4 class="adminBlockHeading">Pick a scene</h4></td></tr>
	<tr class="blockSpacer postSceneExisting"><td class="border #blockClass#"></td></tr>
	<tr class="postSceneExisting">
		<td class="#blockClass#">
			<div id="postSceneCards" class="sceneCards"></div>
		</td>
	</tr>
	<tr class="blockSpacer"><td class="border #blockClass#"></td></tr>
	<tr>
		<td class="#blockClass#">
			<div id="postSceneButtons">
			<button id="postSceneSave" type="button" class="k-button k-primary">Save</button>
			<button id="postSceneNew" type="button" class="k-button k-primary">Start the Scene wizard</button>
			<button id="postSceneEdit" type="button" class="k-button" style="display: none;">Edit this scene</button>
			<button id="postSceneRemove" type="button" class="k-button" style="display: none;">Remove the scene</button>
			</div>
		</td>
	</tr>
</table>
</cfoutput>
