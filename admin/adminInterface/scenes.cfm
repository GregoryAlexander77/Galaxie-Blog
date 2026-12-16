<!--- Scenes window (window 106, 2026-10-19, Galaxie 5), the Scenes icon on the admin home page: every scene, the scrolling
heroes built by assets/js/galaxieScene.js. New scene and Edit open the Scene editor (window 107). A post shows a scene with
<galaxieScene>name</galaxieScene> in its header. The work is done by application.blog.getScenes() (models/Scenes.cfc)
through ProxyController.cfc. See doc/aiDraftArticles/parallaxScenesDesign.cfm. --->
<cfscript>
	sceneAll = application.blog.getScenes().listScenes();
	// Two kinds (11-07, owner): scrolling scenes, and moving heroes (alias post-hero-{postId}, made in a post's Moving hero window, one
	// per post). Radio buttons above the list pick which kind it shows. A moving hero is changed in its post's Moving hero window, never
	// here, so it can't be turned into a scrolling scene or end up on another post.
	try {
		sceneThemeRows = application.blog.themes.getTheme(themeAlias = trim(application.blog.themes.getSelectedThemeAlias()));
		sceneThemeId = arrayLen(sceneThemeRows) ? val(sceneThemeRows[1]["ThemeId"]) : 0;
	} catch (any cfcatch) {
		sceneThemeId = 0;
	}
	sceneList = queryFilter(sceneAll, function (row) { return not reFindNoCase("^(post|collection)-hero-[0-9]+$", row.Alias); });
	heroList = queryFilter(sceneAll, function (row) { return reFindNoCase("^(post|collection)-hero-[0-9]+$", row.Alias); });
	heroPictures = application.blog.getScenes().getHeroPictures();
	heroPostTitles = {};
	if (heroList.recordCount) {
		heroPostRows = queryExecute("SELECT PostId, Title, IsPage FROM Post
		WHERE BlogRef = :getBlogId
		AND PostId IN (:arrayToList)", {
			getBlogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
			arrayToList = { value = arrayToList(arrayMap(listToArray(valueList(heroList.Alias)), function (a) { return reFindNoCase("^post-hero-", a) ? val(listLast(a, '-')) : 0; })), cfsqltype = "cf_sql_integer", list = true }
		}, { datasource = application.dsn });
		cfloop(query="heroPostRows") {
			heroPostTitles[heroPostRows.PostId] = (heroPostRows.IsPage eq 1 ? "Page: " : "") & heroPostRows.Title;
		}
		// A Page Collection's moving hero (collection-hero-{id}, 2026-12-09): keyed "c{id}" so it never meets a post's id.
		for (thisCollectionRow in application.blog.pageCollections.getAllPageCollections()) {
			heroPostTitles["c" & thisCollectionRow.pageCollectionId] = "Collection: " & thisCollectionRow.title;
		}
	}
	// Where the animation library (GSAP) comes from (2026-10-19). "This server only" needs the files in assets/libs/gsap3/.
	sceneLibrarySource = application.blog.getScenes().getSetting("librarySource", "cdn");
	sceneLocalFiles = application.blog.getScenes().getLocalLibraryFiles();
	sceneHasLocal = arrayFind(sceneLocalFiles, "gsap.min.js") and arrayFind(sceneLocalFiles, "ScrollTrigger.min.js");
</cfscript>

<script>
	<!--- The two kinds (11-07): the radio buttons show one list or the other, and the choice is kept for the next time. --->
	$(document).off("change.sceneKind").on("change.sceneKind", "input[name=sceneKind]", function () { showSceneKind($(this).val()); });
	function showSceneKind(kind) {
		$(".sceneKindScrolling").toggle(kind !== "hero"); $(".sceneKindHero").toggle(kind === "hero");
		try { localStorage.setItem("galaxieSceneKind", kind); } catch (e) {}
	}
	$(function () {
		var kind = "scrolling";
		try { kind = localStorage.getItem("galaxieSceneKind") || "scrolling"; } catch (e) {}
		$("input[name=sceneKind][value=" + (kind === "hero" ? "hero" : "scrolling") + "]").prop("checked", true);
		showSceneKind(kind);
	});
	<!--- Theme Settings for the theme in use, scrolled to Blog Theme Style (classic or modern) and lit up for a moment (11-07). --->
	function galaxieOpenThemeStyle(themeId) {
		if (!themeId) { createAdminInterfaceWindow(29); return; }
		createAdminInterfaceWindow(30, themeId);
		var tries = 0, timer = setInterval(function () {
			var win = $("#themeSettingsWindow"), bar = win.find("[data-role=panelbar]").data("kendoPanelBar");
			if ((bar && win.find("input[name=themeStyle]").length) || ++tries > 40) {
				clearInterval(timer);
				if (!bar) { return; }
				<!--- Theme Settings is a set of fold-out sections: open Blog Theme Style and Column Display, then scroll to the choice. --->
				var item = win.find("[data-role=panelbar] > li").filter(function () { return /^\s*Blog Theme Style/.test($(this).children(".k-link, .k-header").first().text()); }).first();
				if (item.length) { bar.expand(item); }
				setTimeout(function () {
					var row = win.find("input[name=themeStyle]").closest("tr").filter(":visible").first();
					if (!row.length) { return; }
					row[0].scrollIntoView({ block: "center" });
					row.css({ outline: "2px solid #f0a020", outlineOffset: "-2px", transition: "outline-color 1s" });
					setTimeout(function () { row.css("outline-color", "transparent"); }, 2500);
				}, 600);
			}
		}, 250);
	}
	<!--- Blog Options at its GreenSock section (it scrolls there itself), with the setting lit up for a moment (11-07, owner). --->
	function galaxieOpenGsapSetting() {
		createAdminInterfaceWindow(38, "greensockanimationlibrary");
		var tries = 0, timer = setInterval(function () {
			var box = $("#includeGsap:visible").first();
			if (box.length || ++tries > 40) {
				clearInterval(timer);
				if (!box.length) { return; }
				setTimeout(function () {
					var row = box.closest("tr");
					row.css({ outline: "2px solid #f0a020", outlineOffset: "-2px", transition: "outline-color 1s" });
					setTimeout(function () { row.css("outline-color", "transparent"); }, 2500);
				}, 500);
			}
		}, 250);
	}
	<!--- Called by the Scene editor after a save, so the list stays current. --->
	function refreshScenesWindow() {
		try {
			$("#scenesWindow").data("kendoWindow").refresh();
		} catch (error) {
			<!--- The window may not be open. --->
		}
	}

	function saveSceneLibrarySource() {
		jQuery.ajax({
			type: "post",
			url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=saveSceneSettings",
			data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", librarySource: $("input[name=sceneLibrarySource]:checked").val() },
			dataType: "json",
			success: function(response) {
				if (typeof response === "string") { try { response = JSON.parse(response); } catch (e) {} }
				$("#sceneLibrarySaved").text(response && response.success ? "Saved." : ((response && response.errorMessage) || "Could not save."));
			},
			error: function(jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } }
		});
	}

	<!--- A reusable moving hero picture (11-07): posts that used it keep their own copies. --->
	function deleteHeroPicture(templateId, name) {
		galaxieConfirm("Delete " + $("<div/>").text(name).html() + "?", "It will no longer be offered in the Moving hero window. Posts that use it keep their own copy.", function () {
			jQuery.ajax({
				type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=deleteSceneTemplate", dataType: "json",
				data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", templateId: templateId },
				success: function (r) { if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} } if (r && r.success) { refreshScenesWindow(); } else { $.when(kendo.ui.ExtAlertDialog.show({ title: "Could not delete", message: (r && r.errorMessage) || "", icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })); } },
				error: function (jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } }
			});
		});
	}

	function deleteScene(sceneId, sceneName, usedBy) {
		<!--- The name is shown as text, never as HTML. --->
		var safeName = $("<div/>").text(sceneName).html();
		var used = usedBy > 0 ? (usedBy === 1 ? "1 post shows this scene. It will show nothing in its place. " : usedBy + " posts show this scene. They will show nothing in its place. ") : "No posts show this scene. ";
		$.when(kendo.ui.ExtYesNoDialog.show({ title: "Delete " + safeName + "?", message: used + "This can't be undone.", icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function(answer) {
			if (answer['button'] !== 'Yes') { return; }
			jQuery.ajax({
				type: "post",
				url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=deleteScene",
				data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", sceneId: sceneId },
				dataType: "json",
				success: function(response) {
					if (response && response.success) {
						refreshScenesWindow();
					} else {
						$.when(kendo.ui.ExtAlertDialog.show({ title: "Could not delete", message: response.errorMessage, icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }));
					}
				},
				error: function(jqXHR, textStatus, error) {
					if (jqXHR.status === 403) { createLoginWindow(); }
				}
			});
		});
	}
</script>

<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
<cfoutput>
<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
	<colgroup><col style="width: 20%"><col></colgroup>
	<tr><td colspan="2" class="#blockClass#">There are two kinds of scenes. A <strong>scrolling scene</strong> tells a story as the reader scrolls: a moving picture at the top, then text, pictures and forms that come in one after another. A <strong>moving hero</strong> is just the moving picture at the top of one post, made in that post's Hero window.</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<!--- The modern theme style is the setting that hides the sidebar (11-07, owner: link it): Theme Settings for the theme in use,
	scrolled to Blog Theme Style. --->
	<tr><td colspan="2" class="#blockClass#">Scenes look best with a <cfif application.blog.users.windowOpens(30)><a href="javascript:galaxieOpenThemeStyle(#sceneThemeId#);">modern theme</a><cfelse>modern theme</cfif>, which hides the sidebar.</td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#">
		<div id="sceneKinds" role="radiogroup" aria-label="Which scenes to show" style="display: flex; flex-wrap: wrap; gap: 6px 18px; margin-bottom: 10px;">
			<label><input type="radio" name="sceneKind" value="scrolling" class="k-radio" checked> Scrolling scenes (#sceneList.recordCount#)</label>
			<label><input type="radio" name="sceneKind" value="hero" class="k-radio"> Moving heroes (#heroList.recordCount#)</label>
		</div>
		<div class="sceneKindScrolling"><button type="button" class="k-button k-primary" onclick="createAdminInterfaceWindow(121, 0);" title="A scene that plays as readers scroll down, made with the Scene wizard">New scrolling scene</button></div>
		<div class="sceneKindHero" style="display: none;">
			<button type="button" class="k-button k-primary" onclick="createAdminInterfaceWindow(107, 'newHeroPicture');" title="Your own layered picture for moving heroes">New moving hero picture</button>
			<div class="k-form-hint">Your own layered picture, offered in every post's Moving hero window. To put a moving hero on a post, open the post's Hero window and choose Moving hero.</div>
		</div>
	</td></tr>

	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr>
		<td colspan="2" class="#blockClass#">
		<div class="sceneKindHero" style="display: none;">
		<cfif arrayLen(heroPictures)>
			<h4 class="adminBlockHeading">Your moving hero pictures</h4>
			<table width="100%" cellpadding="4" cellspacing="0" border="0" style="margin-bottom: 14px;">
				<tbody>
				<!--- Alternating rows, white (k-content) first (owner 11-19). --->
				<cfset sceneRowClass = "">
				<cfloop array="#heroPictures#" index="thisPicture">
					<cfset sceneRowClass = HtmlUtilsObj.getKendoClass(sceneRowClass)>
					<tr class="#sceneRowClass#">
						<td style="border-top: 1px solid ##ddd;">#encodeForHtml(thisPicture.name)#</td>
						<td style="border-top: 1px solid ##ddd;" align="right" nowrap="nowrap">
							<button type="button" class="k-button" onclick="createAdminInterfaceWindow(107, 'heroPicture:#thisPicture.templateId#');">Edit</button>
							<button type="button" class="k-button" onclick="deleteHeroPicture(#thisPicture.templateId#, '#encodeForHtmlAttribute(encodeForJavaScript(thisPicture.name))#');">Delete</button>
						</td>
					</tr>
				</cfloop>
				</tbody>
			</table>
			<h4 class="adminBlockHeading">On posts</h4>
		</cfif>
		<cfif not heroList.recordCount>
			No moving heroes on posts yet.
		<cfelse>
			<table width="100%" cellpadding="4" cellspacing="0" border="0">
				<cfif not session.isMobile>
				<thead><tr><th align="left">Moving hero</th><th align="left">On</th><th align="left">Status</th><th></th></tr></thead>
				</cfif>
				<tbody>
				<cfset sceneRowClass = "">
				<cfloop query="heroList">
					<cfscript>
						sceneRowClass = HtmlUtilsObj.getKendoClass(sceneRowClass);
						thisHeroPostId = val(listLast(heroList.Alias, "-"));
						thisHeroIsCollection = reFindNoCase("^collection-hero-", heroList.Alias) gt 0;
						thisHeroKey = (thisHeroIsCollection ? "c" : "") & thisHeroPostId;
						thisHeroOn = structKeyExists(heroPostTitles, thisHeroKey) ? heroPostTitles[thisHeroKey] : (thisHeroIsCollection ? "A collection that was deleted" : "A post that was deleted");
						// The picture's name, without the post's title in brackets that the list's On column shows.
						thisHeroName = reReplace(heroList.Name, "\s*\(.*\)$", "");
					</cfscript>
					<tr class="#sceneRowClass#">
						<td style="border-top: 1px solid ##ddd;">#encodeForHtml(thisHeroName)#<cfif session.isMobile><br>On #encodeForHtml(thisHeroOn)#</cfif></td>
						<cfif not session.isMobile><td style="border-top: 1px solid ##ddd;">#encodeForHtml(thisHeroOn)#</td></cfif>
						<td style="border-top: 1px solid ##ddd;">#heroList.Active eq 1 ? "Active" : "Inactive"#</td>
						<td style="border-top: 1px solid ##ddd;" align="right" nowrap="nowrap">
							<cfif structKeyExists(heroPostTitles, thisHeroKey)>
							<button type="button" class="k-button" onclick="window.currentEnclosureEntityType = '#thisHeroIsCollection ? "pageCollection" : ""#'; createAdminInterfaceWindow(119, #thisHeroPostId#);" title="Opens its Moving hero window">Edit</button>
							<button type="button" class="k-button" onclick="createAdminInterfaceWindow(107, #heroList.SceneId#);" title="The layers, fades and other fine details, in the advanced editor">Advanced</button>
							<cfelse>
							<button type="button" class="k-button" onclick="deleteScene(#heroList.SceneId#, '#encodeForHtmlAttribute(encodeForJavaScript(thisHeroName))#', 0);">Delete</button>
							</cfif>
						</td>
					</tr>
				</cfloop>
				</tbody>
			</table>
		</cfif>
		</div>
		<div class="sceneKindScrolling">
		<cfif not sceneList.recordCount>
			No scrolling scenes yet. Click New scrolling scene to make one.
		<cfelse>
			<table width="100%" cellpadding="4" cellspacing="0" border="0">
				<cfif not session.isMobile>
				<thead>
					<tr>
						<th align="left">Scene</th>
						<th align="left">Name in posts</th>
						<th align="left">Shown on</th>
						<th align="left">Status</th>
						<th></th>
					</tr>
				</thead>
				</cfif>
				<tbody>
				<cfset sceneRowClass = "">
				<cfloop query="sceneList">
					<cfscript>
						sceneRowClass = HtmlUtilsObj.getKendoClass(sceneRowClass);
						thisUsedBy = arrayLen(application.blog.getScenes().getPostIdsUsing(sceneList.Alias));
						thisUsedText = thisUsedBy eq 0 ? "No posts yet" : thisUsedBy & (thisUsedBy eq 1 ? " post" : " posts");
						thisStatus = sceneList.Active eq 1 ? "Active" : "Inactive";
						thisJsName = encodeForJavaScript(sceneList.Name);
					</cfscript>
					<cfif session.isMobile>
					<tr class="#sceneRowClass#">
						<td style="border-top: 1px solid ##ddd; padding: 8px 4px;">
							<a href="javascript:createAdminInterfaceWindow(107, #sceneList.SceneId#);">#encodeForHtml(sceneList.Name)#</a><br>
							#encodeForHtml(sceneList.Alias)#. #thisUsedText#. #thisStatus#<br>
							<button type="button" class="k-button" onclick="createAdminInterfaceWindow(107, #sceneList.SceneId#);">Edit</button>
							<button type="button" class="k-button" onclick="deleteScene(#sceneList.SceneId#, '#encodeForHtmlAttribute(thisJsName)#', #thisUsedBy#);">Delete</button>
						</td>
					</tr>
					<cfelse>
					<tr class="#sceneRowClass#">
						<td style="border-top: 1px solid ##ddd;"><a href="javascript:createAdminInterfaceWindow(107, #sceneList.SceneId#);">#encodeForHtml(sceneList.Name)#</a></td>
						<td style="border-top: 1px solid ##ddd;">#encodeForHtml(sceneList.Alias)#</td>
						<td style="border-top: 1px solid ##ddd;">#thisUsedText#</td>
						<td style="border-top: 1px solid ##ddd;">#thisStatus#</td>
						<td style="border-top: 1px solid ##ddd;" align="right" nowrap="nowrap">
							<button type="button" class="k-button" onclick="createAdminInterfaceWindow(107, #sceneList.SceneId#);">Edit</button>
							<button type="button" class="k-button" onclick="deleteScene(#sceneList.SceneId#, '#encodeForHtmlAttribute(thisJsName)#', #thisUsedBy#);">Delete</button>
						</td>
					</tr>
					</cfif>
				</cfloop>
				</tbody>
			</table>
		</cfif>
		</div>
		</td>
	</tr>

	<tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
	<cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Animation library</h4></td></tr>
	<tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
	<!--- Moved to Blog Options (2026-10-20): GreenSock on or off, and where it loads from, are set in one place. --->
	<tr><td colspan="2" class="#blockClass#">Scenes move with GreenSock (GSAP), a free animation library. Whether it is on, and whether it loads from Cloudflare or from this server, is set by the <cfif application.blog.users.windowOpens(38)><a href="javascript:galaxieOpenGsapSetting();">GreenSock setting</a><cfelse>GreenSock setting</cfif> in Blog Options.</td></tr>
</table>
</cfoutput>
