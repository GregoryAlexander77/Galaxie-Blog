<!--- Configure Homepage window - a stand-alone, narrow icon/window rather than a Blog Options panel (see doc/pageCollectionsDesign for the design). Shows the current homepage state in plain language, plus three INDEPENDENT, additive toggles, stacked in a fixed order when live: Featured Pages, then Featured Collections, then recent Blog Posts. EXCEPTION: Pages on with exactly one page selected makes that Page's own full content the entire homepage instead of a card - see index.cfm's pageTypeId 9 vs 24 split. --->
<cfscript>
	homepageSettings = application.blog.pageCollections.getHomepageSettings();
	allPages = application.blog.pageCollections.getPagesForDropdown();
	eligibleCollections = application.blog.pageCollections.getEligiblePageCollectionsForHomepage();
	// A button that would open an empty list opens the window to add one instead (owner, 10-16).
	homepageCollectionCount = arrayLen(application.blog.pageCollections.getAllPageCollections());
	// Site Introduction (2026-12-11, owner): the home page's heading (H1) and a short paragraph under it, which search
	// engines read too. In Blog Options for a day; back here because it is on the page. The paragraph is the blog's shared TinyMCE
	// editor with a small toolbar and no menu bar (tinyMce.cfm, case homeIntroEditor); HomeSeo.cleanIntroHtml cleans it.
	homeSeoObj = application.blog.getHomeSeo();
	homeSeo = homeSeoObj.get();
	homeSeoLimits = homeSeoObj.getLimits();
	selectorId = "homeIntroEditor";
	editorHeight = "220";
	imageHandlerUrl = "";
	contentVar = homeSeoObj.introHtml(homeSeo.intro);
	imageMediaIdField = "homeIntroMediaId";
	imageClass = "entryImage";
	toolbarString = "undo redo | bold italic underline | link unlink | removeformat";
	includeMaps = false;
	includeCommonCss = false;
	// Opened from the "Released" message (2026-11-11, owner 11-08: Yes opened this window and nothing said where the page goes):
	// a page's id comes checked under Featured Pages with the page picked, and "blogPosts" comes with Blog Posts checked, ready to Save.
	// Only the form starts that way; the summary at the top still says what the homepage shows now.
	formShowPages = homepageSettings.showPages;
	formPageIdList = homepageSettings.showPages ? homepageSettings.pageIdList : "";
	formShowBlogPosts = homepageSettings.showBlogPosts;
	formAddedPageTitle = "";
	formAddedBlogPosts = false;
	if (structKeyExists(URL, "optArgs") and isSimpleValue(URL.optArgs)) {
		if (URL.optArgs eq "blogPosts" and not formShowBlogPosts) {
			formShowBlogPosts = true;
			formAddedBlogPosts = true;
		} else if (isNumeric(URL.optArgs) and not listFind(formPageIdList, int(URL.optArgs))) {
			for (pg in allPages) {
				if (pg.postId eq int(URL.optArgs)) {
					formShowPages = true;
					formPageIdList = listAppend(formPageIdList, pg.postId);
					formAddedPageTitle = pg.title;
				}
			}
		}
	}
</cfscript>
<cfinclude template="#application.baseUrl#/includes/templates/js/tinyMce.cfm">

<script>

	$(document).ready(function() {

		<!--- A plain <select multiple> bound to a Kendo MultiSelect does NOT preserve click order in its own value() once the user starts selecting/deselecting - it re-renders tags in the underlying dataSource's order instead. Track selection order ourselves via the select/deselect events and use this array (not .value()) when submitting. Seeded from the server-rendered order (homepageSettings.pageIdList/collectionIdList), which is already the saved selection order. --->
		var pageSelectionOrder = [<cfloop list="#formPageIdList#" index="tid"><cfoutput>"#tid#",</cfoutput></cfloop>];
		var collectionSelectionOrder = [<cfloop list="#homepageSettings.collectionIdList#" index="tid"><cfoutput>"#tid#",</cfoutput></cfloop>];

		<!--- Auto-bound from the <option> tags already rendered on the <select> - same approach as the Page Collections multi-select on the Page editor. noDataTemplate offers a way out when there's nothing to pick yet, same "not found, add it?" pattern used throughout the admin. --->
		var homepagePageMultiSelect = $("#homepagePageId").kendoMultiSelect({
			autoBind: true,
			filter: "contains",
			noDataTemplate: $("#addPageNoData").html(),
			placeholder: "Select one or more pages...",
			select: function(e) {
				<!--- Auto-bound from plain <option value>text</option> tags, so Kendo's default dataItem schema is {text, value} - not {postId, title}. --->
				var selectedId = String(this.dataItem(e.item).value);
				if (pageSelectionOrder.indexOf(selectedId) === -1) {
					pageSelectionOrder.push(selectedId);
				}
				renderOrderList("page");
			},
			deselect: function(e) {
				var deselectedId = String(e.dataItem.value);
				pageSelectionOrder = pageSelectionOrder.filter(function(id) { return id !== deselectedId; });
				renderOrderList("page");
			}
		}).data("kendoMultiSelect");
		var homepageCollectionMultiSelect = $("#homepageCollectionId").kendoMultiSelect({
			autoBind: true,
			filter: "contains",
			noDataTemplate: $("#addCollectionNoData").html(),
			placeholder: "Select one or more collections...",
			select: function(e) {
				<!--- Same {text, value} schema as the pages multiselect above - auto-bound from plain <option value>text</option> tags. --->
				var selectedId = String(this.dataItem(e.item).value);
				if (collectionSelectionOrder.indexOf(selectedId) === -1) {
					collectionSelectionOrder.push(selectedId);
				}
				renderOrderList("collection");
			},
			deselect: function(e) {
				var deselectedId = String(e.dataItem.value);
				collectionSelectionOrder = collectionSelectionOrder.filter(function(id) { return id !== deselectedId; });
				renderOrderList("collection");
			}
		}).data("kendoMultiSelect");
		<!--- Kendo measures the underlying <select>'s width when the widget initializes, which happens while
		#homepageCollectionPicker is still hidden (0 width) - a CSS percentage on the select itself gets ignored
		in that case, so the wrapper is resized explicitly here instead. --->
		homepageCollectionMultiSelect.wrapper.css("width", "60%");

		<!--- Ordering (2026-12-08; its own window since 2026-12-09, owner: "broken up into two interfaces to make it cleaner").
		The MultiSelect's own tags can't be reordered, and it shows them in its list's order, so the order is kept in
		pageSelectionOrder/collectionSelectionOrder: a pick is added at the end. With two or more picked, a Sort button under the
		box shows the order and opens a small window to drag it (a Kendo Sortable, the same drag list as a collection's members).
		Done keeps the new order; closing the window any other way keeps the old one. Save sends the order. --->
		function orderedItems(kind) {
			var multiSelect = kind === "page" ? homepagePageMultiSelect : homepageCollectionMultiSelect;
			var order = kind === "page" ? pageSelectionOrder : collectionSelectionOrder;
			var items = multiSelect.dataSource.data();
			var out = [];
			for (var i = 0; i < order.length; i++) {
				for (var j = 0; j < items.length; j++) {
					if (String(items[j].value) === order[i]) {
						out.push({ id: order[i], text: items[j].text });
					}
				}
			}
			return out;
		}
		function renderOrderList(kind) {
			var block = $("#homepage" + (kind === "page" ? "Page" : "Collection") + "OrderBlock");
			var items = orderedItems(kind);
			block.find(".homepageOrderNow").text(items.map(function(item, i) { return (i + 1) + ". " + item.text; }).join("   "));
			block.toggle(items.length > 1);
		}
		function openSortWindow(kind) {
			var items = orderedItems(kind);
			var box = $("<div></div>");
			var list = $("<ul class='homepageOrder k-content'></ul>");
			for (var i = 0; i < items.length; i++) {
				list.append($("<li></li>").attr("data-id", items[i].id).text("\u2630 " + items[i].text));
			}
			var done = $("<button type='button' class='k-button k-primary'>Done</button>");
			var cancel = $("<button type='button' class='k-button' style='margin-left: 6px;'>Cancel</button>");
			box.append($("<p class='k-form-hint' style='display: block; margin-top: 0;'></p>").text("Drag them into the order they'll have on the homepage."), list, $("<p style='margin-bottom: 0;'></p>").append(done, cancel));
			$("body").append(box);
			list.kendoSortable({
				hint: function(element) { return element.clone().addClass("k-state-hover"); },
				placeholder: function(element) { return element.clone().css("visibility", "hidden"); }
			});
			var win = box.kendoWindow({
				title: kind === "page" ? "Sort the featured pages" : "Sort the featured collections",
				modal: true,
				width: 420,
				close: function() { setTimeout(function() { win.destroy(); }, 0); }
			}).data("kendoWindow");
			done.on("click", function() {
				var ids = list.find("li").map(function() { return String($(this).data("id")); }).get();
				if (kind === "page") { pageSelectionOrder = ids; } else { collectionSelectionOrder = ids; }
				renderOrderList(kind);
				win.close();
			});
			cancel.on("click", function() { win.close(); });
			win.center().open();
		}
		$(".homepageSortButton").on("click", function() { openSortWindow($(this).data("kind")); });
		renderOrderList("page");
		renderOrderList("collection");

		function togglePickerVisibility() {
			$("#homepagePagePicker").toggle($("#homepageShowPages").is(':checked'));
			$("#homepageCollectionPicker").toggle($("#homepageShowCollections").is(':checked'));
			<!--- Blog Posts off with other sections on: new posts won't reach the homepage, so say so (2026-10-21). With everything off it's the plain blog listing. --->
			$("#homepageBlogPostsOffNote").toggle(!$("#homepageShowBlogPosts").is(':checked') && ($("#homepageShowPages").is(':checked') || $("#homepageShowCollections").is(':checked')));
		}
		$("#homepageShowPages, #homepageShowCollections, #homepageShowBlogPosts").on('change', togglePickerVisibility);
		togglePickerVisibility();
		<!--- Site Introduction: how many characters are left in the heading. --->
		$(".homeSeoCount").each(function() {
			var box = $("#" + $(this).data("for"));
			var counter = $(this);
			var max = parseInt(counter.data("max"), 10);
			var show = function() { var left = max - box.val().length; counter.text(left + " characters left").css("color", left < 0 ? "#d9534f" : ""); };
			box.on("input", show);
			show();
		});

		<!--- Preview (2026-12-11, owner): the home page in a new tab with what's in this window, saved or not. A form posted to the
		home page with homePreview=1 and this window's csrf token; the page shows these values only to a signed-in admin
		(HomeSeo.isHomePreview) and saves nothing. --->
		$('#configureHomepagePreview').on('click', function(e) {
			e.preventDefault();
			var showPages = $("#homepageShowPages").is(':checked');
			var showCollections = $("#homepageShowCollections").is(':checked');
			var values = {
				homePreview: 1,
				csrfToken: '<cfoutput>#csrfToken#</cfoutput>',
				homePreviewShowPages: showPages,
				homePreviewPageIdList: showPages ? pageSelectionOrder.join(",") : "",
				homePreviewShowCollections: showCollections,
				homePreviewCollectionIdList: showCollections ? collectionSelectionOrder.join(",") : "",
				homePreviewShowBlogPosts: $("#homepageShowBlogPosts").is(':checked'),
				homePreviewHeading: $("#homeSeoHeading").val(),
				homePreviewIntro: (function() { var box = $("#homeIntroEditorBox textarea"); var editor = window.tinymce ? tinymce.get(box.attr("id")) : null; return editor ? editor.getContent() : box.val(); })()
			};
			var previewForm = $('<form method="post" target="galaxieHomePreview" style="display: none"></form>').attr('action', '<cfoutput>#application.baseUrl#</cfoutput>/index.cfm');
			$.each(values, function(name, value) { previewForm.append($('<input type="hidden">').attr('name', name).val(value)); });
			previewForm.appendTo('body').submit().remove();
		});

		var configureHomepageSubmit = $('#configureHomepageSubmit');
		configureHomepageSubmit.on('click', function(e) {
			e.preventDefault();

			var showPages = $("#homepageShowPages").is(':checked');
			var showCollections = $("#homepageShowCollections").is(':checked');
			var showBlogPosts = $("#homepageShowBlogPosts").is(':checked');
			<!--- The dragged order. --->
			var pageIdList = showPages ? pageSelectionOrder.join(",") : "";
			var collectionIdList = showCollections ? collectionSelectionOrder.join(",") : "";

			if (showPages && !pageIdList) {
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Pick at least one", message: "Choose one or more pages to show, or turn Pages off.", icon: "k-ext-warning" }));
				return;
			}
			if (showCollections && !collectionIdList) {
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Pick at least one", message: "Choose one or more collections to show, or turn Collections off.", icon: "k-ext-warning" }));
				return;
			}

			$.when(kendo.ui.ExtWaitDialog.show({ title: "Please wait...", message: "Saving the homepage setting.", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", icon: "k-ext-information" }));

			jQuery.ajax({
				type: 'post',
				url: '<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=saveHomepageSettings',
				data: {
					csrfToken: '<cfoutput>#csrfToken#</cfoutput>',
					homepageShowPages: showPages,
					homepagePageIdList: pageIdList,
					homepageShowCollections: showCollections,
					homepageCollectionIdList: collectionIdList,
					homepageShowBlogPosts: showBlogPosts,
					homeIntroPosted: 1,
					homeSeoHeading: $("#homeSeoHeading").val(),
					homeSeoIntro: (function() { var box = $("#homeIntroEditorBox textarea"); var editor = window.tinymce ? tinymce.get(box.attr("id")) : null; return editor ? editor.getContent() : box.val(); })()
				},
				dataType: "json",
				success: function(response) {
					kendo.ui.ExtWaitDialog.hide();
					if (JSON.parse(response.success) == true) {
						galaxieSaved("The homepage setting was saved.", function() {
							$('#configureHomepageWindow').kendoWindow('destroy');
						});
					} else {
						$.when(kendo.ui.ExtAlertDialog.show({ title: "Could not save", message: response.errorMessage, icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }));
					}
				},
				error: function(jqXHR, textStatus, error) {
					kendo.ui.ExtWaitDialog.hide();
					if (jqXHR.status === 403) {
						createLoginWindow();
					} else {
						$.when(kendo.ui.ExtAlertDialog.show({ title: "Error while consuming the saveHomepageSettings function", message: error, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }));
					}
				}
			});
		});

	});//...document.ready

</script>

<style>
	<!--- Same look as the member list in the Page Collection Detail window. --->
	.homepageOrder { list-style: none; margin: 4px 0 0 0; padding: 0; max-width: 400px; }
	.homepageOrder li { padding: 6px 10px; margin-bottom: 4px; border: 1px solid #ddd; border-radius: 4px; cursor: move; }
</style>

<form id="configureHomepageForm" action="#" method="post" data-role="validator">
<input type="hidden" name="csrfToken" id="csrfToken" value="<cfoutput>#csrfToken#</cfoutput>" />
<!--- Admin block layout (owner's look, 10-16): a block per section, alternating k-content / k-alt, labels in a 20% column. --->
<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
  <colgroup><col style="width: 20%"><col></colgroup>
  <tr>
	<td colspan="2" class="<cfoutput>#blockClass#</cfoutput>">
		<!--- Counts only - the chosen pages and collections are already listed in the dropdowns below, so the titles
		in getHomepageSettings()'s currentText just repeated them. A single page is the exception: that page IS the
		homepage, so its title stays (currentText already says "the page '...'"). --->
		<cfsilent>
		<cfscript>
			if (homepageSettings.showPages and listLen(homepageSettings.pageIdList) eq 1) {
				homepageSummaryText = homepageSettings.currentText;
			} else {
				homepageSummaryParts = [];
				if (homepageSettings.showPages and listLen(homepageSettings.pageIdList)) {
					arrayAppend(homepageSummaryParts, listLen(homepageSettings.pageIdList) & " featured pages");
				}
				if (homepageSettings.showCollections and listLen(homepageSettings.collectionIdList)) {
					arrayAppend(homepageSummaryParts, listLen(homepageSettings.collectionIdList) & " featured " & (listLen(homepageSettings.collectionIdList) eq 1 ? "collection" : "collections"));
				}
				if (homepageSettings.showBlogPosts) {
					arrayAppend(homepageSummaryParts, "the latest blog posts");
				}
				homepageSummaryText = arrayLen(homepageSummaryParts) ? arrayToList(homepageSummaryParts, ", then ") : "the latest posts";
			}
		</cfscript>
		</cfsilent>
		Right now your homepage shows <strong><cfoutput>#homepageSummaryText#</cfoutput></strong>. You can change this below.
	</td>
  </tr>
  <tr class="blockSpacer"><td colspan="2" class="<cfoutput>#blockClass#</cfoutput>"></td></tr>
  <!--- Site Introduction (2026-12-11, owner): first, above Featured Pages and Collections, as it comes first on the home page (owner, 2026-12-11). The heading and paragraph at the top of the home page, also read by search
  engines. Saved with the rest of this window (saveHomepageSettings, homeIntroPosted). The search title, description and structured
  data stay in Blog Options, Search and Analytics. --->
  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
  <tr class="blockSpacer"><td colspan="2" class="border <cfoutput>#blockClass#</cfoutput>"></td></tr>
  <cfoutput>
  <tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Site Introduction (optional)</h4>A heading and a few sentences at the top of your home page that say what your site is.</td></tr>
  <tr>
	<td colspan="2" class="#blockClass#"><blockquote class="k-notification-info"><p>This shows at the top of your home page, for every visitor. It's also your site's search description: search engines show its first words under your home page's link, unless you set a search description in <a href="javascript:createAdminInterfaceWindow(38, 'searchandanalytics');">Blog Options</a>. The heading is your home page's main heading (H1). Say what your site is, in the words people search for.</p><p>Don't want one? Leave the heading and the paragraph blank: nothing shows on your home page, not even the line under it, and search engines get your blog's own description.</p></blockquote></td>
  </tr>
  <tr valign="top">
	<td align="right" class="#blockClass#"><label for="homeSeoHeading">Heading:</label></td>
	<td class="#blockClass#">
		<input type="text" class="k-textbox" id="homeSeoHeading" name="homeSeoHeading" value="#encodeForHtmlAttribute(homeSeo.heading)#" style="width: 95%">
		<div class="k-form-hint" style="display: block;">Not shown when one page is your whole homepage: that page's title is its heading. <span class="homeSeoCount" data-for="homeSeoHeading" data-max="#homeSeoLimits.heading#"></span></div>
	</td>
  </tr>
  <tr valign="top">
	<td align="right" class="#blockClass#"><label for="#selectorName#">Paragraph:</label></td>
	<td class="#blockClass#">
		<div id="homeIntroEditorBox" style="width: 95%"><textarea id="#selectorName#"></textarea></div>
		<div class="k-form-hint" style="display: block;">Two or three sentences. Use the toolbar for bold, italic and links; other formatting is left out on the page.</div>
	</td>
  </tr>
  </cfoutput>
  <tr class="blockSpacer"><td colspan="2" class="<cfoutput>#blockClass#</cfoutput>"></td></tr>
  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
  <tr class="blockSpacer"><td colspan="2" class="border <cfoutput>#blockClass#</cfoutput>"></td></tr>
  <tr><td colspan="2" class="<cfoutput>#blockClass#</cfoutput>">Featured sections appear in this order, under the introduction. Leave all unchecked for the plain blog listing.</td></tr>
  <tr class="blockSpacer"><td colspan="2" class="border <cfoutput>#blockClass#</cfoutput>"></td></tr>
  <tr><td colspan="2" class="<cfoutput>#blockClass#</cfoutput>">Pick one page to show its full content as the entire homepage, or two or more to show them as cards, in the order you pick them. Sort them with the button under the box.</td></tr>
  <tr class="blockSpacer"><td colspan="2" class="border <cfoutput>#blockClass#</cfoutput>"></td></tr>
  <tr valign="top">
	<td align="right" class="<cfoutput>#blockClass#</cfoutput>"><label for="homepageShowPages">Featured Pages:</label></td>
	<td class="<cfoutput>#blockClass#</cfoutput>">
		<input class="k-checkbox" type="checkbox" id="homepageShowPages" name="homepageShowPages" <cfif formShowPages>checked</cfif>>
		<div id="homepagePagePicker" style="margin: 6px 0 0 0;">
			<!--- The chosen pages first, in their saved order, then the rest (2026-10-18). The MultiSelect shows its tags in the
			order of the options, so listing them alphabetically showed the picks in a different order from the homepage. --->
			<cfscript>
				orderedPages = [];
				cfloop(list=formPageIdList, index="savedPageId") {
					for (pg in allPages) {
						if (pg.postId eq savedPageId) {
							arrayAppend(orderedPages, pg);
						}
					}
				}
				for (pg in allPages) {
					if (not listFind(formPageIdList, pg.postId)) {
						arrayAppend(orderedPages, pg);
					}
				}
			</cfscript>
			<cfif len(formAddedPageTitle)><div class="k-form-hint" style="display: block; margin-bottom: 6px;"><cfoutput>#encodeForHtml(formAddedPageTitle)#</cfoutput> is picked below. Click Save to add it.<cfif listLen(formPageIdList) eq 1> On its own, it becomes your whole homepage.</cfif></div></cfif>
			<select id="homepagePageId" name="homepagePageId" multiple="multiple" style="width: 250px">
				<cfloop array="#orderedPages#" index="pg">
					<option value="<cfoutput>#pg.postId#</cfoutput>" <cfif listFind(formPageIdList, pg.postId)>selected</cfif>><cfoutput>#pg.title#</cfoutput></option>
				</cfloop>
			</select>			
			<div class="homepageOrderBlock" id="homepagePageOrderBlock" style="display: none; margin-top: 8px;">
				<div class="k-form-hint homepageOrderNow" style="display: block; margin-bottom: 6px;"></div>
				<button type="button" class="k-button homepageSortButton" data-kind="page">Sort pages</button>
			</div>
			<script id="addPageNoData" type="text/x-kendo-tmpl">
				<div>
					<cfif arrayLen(allPages)>No page matches that.<cfelse>No pages exist yet.</cfif>
				</div>
				<br />
				 <button class="k-button" onclick="createAdminInterfaceWindow(24,'newPage')" ontouchend="createAdminInterfaceWindow(24,'newPage')">Create a page</button>
			</script>
		</div>
	</td>
  </tr>
  <tr class="blockSpacer"><td colspan="2" class="<cfoutput>#blockClass#</cfoutput>"></td></tr>
  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
  <tr class="blockSpacer"><td colspan="2" class="border <cfoutput>#blockClass#</cfoutput>"></td></tr>
  <tr><td colspan="2" class="<cfoutput>#blockClass#</cfoutput>">One card per collection, in the order you pick them. Sort them with the button under the box.</td></tr>
  <tr class="blockSpacer"><td colspan="2" class="border <cfoutput>#blockClass#</cfoutput>"></td></tr>
  <tr valign="top">
	<td align="right" class="<cfoutput>#blockClass#</cfoutput>"><label for="homepageShowCollections">Featured Collections:</label></td>
	<td class="<cfoutput>#blockClass#</cfoutput>">
		<input class="k-checkbox" type="checkbox" id="homepageShowCollections" name="homepageShowCollections" <cfif homepageSettings.showCollections>checked</cfif>>
		<div id="homepageCollectionPicker" style="margin: 6px 0 0 0;">
			<!--- The chosen collections first, in their saved order (the order on the homepage), then the rest - see the pages above. --->
			<cfscript>
				orderedCollections = [];
				cfloop(list=homepageSettings.collectionIdList, index="savedCollectionId") {
					for (pc in eligibleCollections) {
						if (pc.pageCollectionId eq savedCollectionId) {
							arrayAppend(orderedCollections, pc);
						}
					}
				}
				for (pc in eligibleCollections) {
					if (not listFind(homepageSettings.collectionIdList, pc.pageCollectionId)) {
						arrayAppend(orderedCollections, pc);
					}
				}
			</cfscript>
			<select id="homepageCollectionId" name="homepageCollectionId" multiple="multiple" style="width: 60%">
				<cfloop array="#orderedCollections#" index="pc">
					<option value="<cfoutput>#pc.pageCollectionId#</cfoutput>" <cfif listFind(homepageSettings.collectionIdList, pc.pageCollectionId)>selected</cfif>><cfoutput>#pc.title#</cfoutput></option>
				</cfloop>
			</select>			
			<div class="homepageOrderBlock" id="homepageCollectionOrderBlock" style="display: none; margin-top: 8px;">
				<div class="k-form-hint homepageOrderNow" style="display: block; margin-bottom: 6px;"></div>
				<button type="button" class="k-button homepageSortButton" data-kind="collection">Sort collections</button>
			</div>
			<script id="addCollectionNoData" type="text/x-kendo-tmpl">
				<div>
					<cfif arrayLen(eligibleCollections)>No collection matches that.<cfelse>No page collections are ready yet - a collection needs at least 2 pages before it can be featured here.</cfif>
				</div>
				<br />
				 <cfif homepageCollectionCount><button class="k-button" title="Add, change or reorder your page collections" onclick="createAdminInterfaceWindow(68)" ontouchend="createAdminInterfaceWindow(68)">Manage Page Collections</button><cfelse><button class="k-button" title="A set of pages shown together, such as a series" onclick="createAdminInterfaceWindow(24,'newPageCollection')" ontouchend="createAdminInterfaceWindow(24,'newPageCollection')">Create a Page Collection</button></cfif>
			</script>
		</div>
	</td>
  </tr>
  <tr class="blockSpacer"><td colspan="2" class="<cfoutput>#blockClass#</cfoutput>"></td></tr>
  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
  <tr class="blockSpacer"><td colspan="2" class="border <cfoutput>#blockClass#</cfoutput>"></td></tr>
  <tr><td colspan="2" class="<cfoutput>#blockClass#</cfoutput>">Your most recent posts, with a View All Posts link.<span id="homepageBlogPostsOffNote" style="display: none"> With this off, new posts won't appear on your homepage.</span></td></tr>
  <tr class="blockSpacer"><td colspan="2" class="border <cfoutput>#blockClass#</cfoutput>"></td></tr>
  <tr valign="top">
	<td align="right" class="<cfoutput>#blockClass#</cfoutput>"><label for="homepageShowBlogPosts">Blog Posts:</label></td>
	<td class="<cfoutput>#blockClass#</cfoutput>">
		<input class="k-checkbox" type="checkbox" id="homepageShowBlogPosts" name="homepageShowBlogPosts" <cfif formShowBlogPosts>checked</cfif>><cfif formAddedBlogPosts><span class="k-form-hint"> Checked for you. Click Save to show your latest posts on your homepage.</span></cfif>		
	</td>
  </tr>
  <tr class="blockSpacer"><td colspan="2" class="<cfoutput>#blockClass#</cfoutput>"></td></tr>
  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
  <tr class="blockSpacer"><td colspan="2" class="border <cfoutput>#blockClass#</cfoutput>"></td></tr>
  <tr>
	<td class="<cfoutput>#blockClass#</cfoutput>"></td>
	<td class="<cfoutput>#blockClass#</cfoutput>"><button id="configureHomepageSubmit" name="configureHomepageSubmit" class="k-button k-primary" type="button">Save</button> <button id="configureHomepagePreview" name="configureHomepagePreview" class="k-button" type="button" title="Opens your home page in a new tab with what's in this window. Nothing is saved.">Preview</button></td>
  </tr>
</table>
</form>
