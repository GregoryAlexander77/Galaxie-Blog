<!--- Configure Homepage window - a stand-alone, narrow icon/window rather than a Blog Options panel (see doc/pageCollectionsDesign for the design). Shows the current homepage state in plain language, plus three INDEPENDENT, additive toggles, stacked in a fixed order when live: Featured Pages, then Featured Collections, then recent Blog Posts. EXCEPTION: Pages on with exactly one page selected makes that Page's own full content the entire homepage instead of a card - see index.cfm's pageTypeId 9 vs 24 split. --->
<cfset homepageSettings = application.blog.pageCollections.getHomepageSettings()>
<cfset allPages = application.blog.pageCollections.getPagesForDropdown()>
<cfset eligibleCollections = application.blog.pageCollections.getEligiblePageCollectionsForHomepage()>
<!--- A button that would open an empty list opens the window to add one instead (owner, 10-16). --->
<cfset homepageCollectionCount = arrayLen(application.blog.pageCollections.getAllPageCollections())>
<!--- Opened from the "Released" message (2026-11-11, owner 11-08: Yes opened this window and nothing said where the page goes):
a page's id comes checked under Featured Pages with the page picked, and "blogPosts" comes with Blog Posts checked, ready to Save.
Only the form starts that way; the summary at the top still says what the homepage shows now. --->
<cfset formShowPages = homepageSettings.showPages>
<cfset formPageIdList = homepageSettings.showPages ? homepageSettings.pageIdList : "">
<cfset formShowBlogPosts = homepageSettings.showBlogPosts>
<cfset formAddedPageTitle = "">
<cfset formAddedBlogPosts = false>
<cfif structKeyExists(URL, "optArgs") and isSimpleValue(URL.optArgs)>
	<cfif URL.optArgs eq "blogPosts" and not formShowBlogPosts>
		<cfset formShowBlogPosts = true>
		<cfset formAddedBlogPosts = true>
	<cfelseif isNumeric(URL.optArgs) and not listFind(formPageIdList, int(URL.optArgs))>
		<cfloop array="#allPages#" index="pg">
			<cfif pg.postId eq int(URL.optArgs)>
				<cfset formShowPages = true>
				<cfset formPageIdList = listAppend(formPageIdList, pg.postId)>
				<cfset formAddedPageTitle = pg.title>
			</cfif>
		</cfloop>
	</cfif>
</cfif>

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
				syncOrderFromList("page");
				if (pageSelectionOrder.indexOf(selectedId) === -1) {
					pageSelectionOrder.push(selectedId);
				}
				renderOrderList("page");
			},
			deselect: function(e) {
				var deselectedId = String(e.dataItem.value);
				syncOrderFromList("page");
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
				syncOrderFromList("collection");
				if (collectionSelectionOrder.indexOf(selectedId) === -1) {
					collectionSelectionOrder.push(selectedId);
				}
				renderOrderList("collection");
			},
			deselect: function(e) {
				var deselectedId = String(e.dataItem.value);
				syncOrderFromList("collection");
				collectionSelectionOrder = collectionSelectionOrder.filter(function(id) { return id !== deselectedId; });
				renderOrderList("collection");
			}
		}).data("kendoMultiSelect");
		<!--- Kendo measures the underlying <select>'s width when the widget initializes, which happens while
		#homepageCollectionPicker is still hidden (0 width) - a CSS percentage on the select itself gets ignored
		in that case, so the wrapper is resized explicitly here instead. --->
		homepageCollectionMultiSelect.wrapper.css("width", "60%");

		<!--- Drag to order (2026-12-08). The MultiSelect's own tags can't be reordered, and it shows them in its list's
		order, so the picks are also listed underneath, in the order they'll be on the homepage, as a Kendo Sortable (the
		same drag list as a collection's members). The list is the order that is saved; it's shown once there are two. --->
		function syncOrderFromList(kind) {
			var ids = $("#homepage" + (kind === "page" ? "Page" : "Collection") + "Order li").map(function() { return String($(this).data("id")); }).get();
			if (kind === "page") { pageSelectionOrder = ids; } else { collectionSelectionOrder = ids; }
		}
		function renderOrderList(kind) {
			var multiSelect = kind === "page" ? homepagePageMultiSelect : homepageCollectionMultiSelect;
			var order = kind === "page" ? pageSelectionOrder : collectionSelectionOrder;
			var list = $("#homepage" + (kind === "page" ? "Page" : "Collection") + "Order");
			var items = multiSelect.dataSource.data();
			list.empty();
			for (var i = 0; i < order.length; i++) {
				for (var j = 0; j < items.length; j++) {
					if (String(items[j].value) === order[i]) {
						list.append($("<li></li>").attr("data-id", order[i]).text("\u2630 " + items[j].text));
					}
				}
			}
			list.closest(".homepageOrderBlock").toggle(order.length > 1);
		}
		$("#homepagePageOrder, #homepageCollectionOrder").kendoSortable({
			hint: function(element) { return element.clone().addClass("k-state-hover"); },
			placeholder: function(element) { return element.clone().css("visibility", "hidden"); }
		});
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

		var configureHomepageSubmit = $('#configureHomepageSubmit');
		configureHomepageSubmit.on('click', function(e) {
			e.preventDefault();

			var showPages = $("#homepageShowPages").is(':checked');
			var showCollections = $("#homepageShowCollections").is(':checked');
			var showBlogPosts = $("#homepageShowBlogPosts").is(':checked');
			<!--- The dragged order. --->
			syncOrderFromList("page");
			syncOrderFromList("collection");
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
					homepageShowBlogPosts: showBlogPosts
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
		<cfif homepageSettings.showPages and listLen(homepageSettings.pageIdList) eq 1>
			<cfset homepageSummaryText = homepageSettings.currentText>
		<cfelse>
			<cfset homepageSummaryParts = []>
			<cfif homepageSettings.showPages and listLen(homepageSettings.pageIdList)>
				<cfset arrayAppend(homepageSummaryParts, listLen(homepageSettings.pageIdList) & " featured pages")>
			</cfif>
			<cfif homepageSettings.showCollections and listLen(homepageSettings.collectionIdList)>
				<cfset arrayAppend(homepageSummaryParts, listLen(homepageSettings.collectionIdList) & " featured " & (listLen(homepageSettings.collectionIdList) eq 1 ? "collection" : "collections"))>
			</cfif>
			<cfif homepageSettings.showBlogPosts>
				<cfset arrayAppend(homepageSummaryParts, "the latest blog posts")>
			</cfif>
			<cfset homepageSummaryText = arrayLen(homepageSummaryParts) ? arrayToList(homepageSummaryParts, ", then ") : "the latest posts">
		</cfif>
		</cfsilent>
		Right now your homepage shows <strong><cfoutput>#homepageSummaryText#</cfoutput></strong>. You can change this below.
	</td>
  </tr>
  <tr class="blockSpacer"><td colspan="2" class="border <cfoutput>#blockClass#</cfoutput>"></td></tr>
  <tr><td colspan="2" class="<cfoutput>#blockClass#</cfoutput>">Sections appear in this order. Leave all unchecked for the plain blog listing.</td></tr>
  <tr class="blockSpacer"><td colspan="2" class="<cfoutput>#blockClass#</cfoutput>"></td></tr>
  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
  <tr class="blockSpacer"><td colspan="2" class="border <cfoutput>#blockClass#</cfoutput>"></td></tr>
  <tr><td colspan="2" class="<cfoutput>#blockClass#</cfoutput>">Pick one page to show its full content as the entire homepage, or two or more to show them as cards, in the order you pick them. Drag them under the box to change the order.</td></tr>
  <tr class="blockSpacer"><td colspan="2" class="border <cfoutput>#blockClass#</cfoutput>"></td></tr>
  <tr valign="top">
	<td align="right" class="<cfoutput>#blockClass#</cfoutput>"><label for="homepageShowPages">Featured Pages:</label></td>
	<td class="<cfoutput>#blockClass#</cfoutput>">
		<input class="k-checkbox" type="checkbox" id="homepageShowPages" name="homepageShowPages" <cfif formShowPages>checked</cfif>>
		<div id="homepagePagePicker" style="margin: 6px 0 0 0;">
			<!--- The chosen pages first, in their saved order, then the rest (2026-10-18). The MultiSelect shows its tags in the
			order of the options, so listing them alphabetically showed the picks in a different order from the homepage. --->
			<cfset orderedPages = []>
			<cfloop list="#formPageIdList#" index="savedPageId">
				<cfloop array="#allPages#" index="pg">
					<cfif pg.postId eq savedPageId><cfset arrayAppend(orderedPages, pg)></cfif>
				</cfloop>
			</cfloop>
			<cfloop array="#allPages#" index="pg">
				<cfif not listFind(formPageIdList, pg.postId)><cfset arrayAppend(orderedPages, pg)></cfif>
			</cfloop>
			<cfif len(formAddedPageTitle)><div class="k-form-hint" style="display: block; margin-bottom: 6px;"><cfoutput>#encodeForHtml(formAddedPageTitle)#</cfoutput> is picked below. Click Save to add it.<cfif listLen(formPageIdList) eq 1> On its own, it becomes your whole homepage.</cfif></div></cfif>
			<select id="homepagePageId" name="homepagePageId" multiple="multiple" style="width: 250px">
				<cfloop array="#orderedPages#" index="pg">
					<option value="<cfoutput>#pg.postId#</cfoutput>" <cfif listFind(formPageIdList, pg.postId)>selected</cfif>><cfoutput>#pg.title#</cfoutput></option>
				</cfloop>
			</select>			
			<div class="homepageOrderBlock" style="display: none;">
				<div class="k-form-hint" style="display: block; margin-top: 8px;">Order on the homepage. Drag to change it.</div>
				<ul class="homepageOrder k-content" id="homepagePageOrder"></ul>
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
  <tr><td colspan="2" class="<cfoutput>#blockClass#</cfoutput>">One card per collection, in the order you pick them. Drag them under the box to change the order.</td></tr>
  <tr class="blockSpacer"><td colspan="2" class="border <cfoutput>#blockClass#</cfoutput>"></td></tr>
  <tr valign="top">
	<td align="right" class="<cfoutput>#blockClass#</cfoutput>"><label for="homepageShowCollections">Featured Collections:</label></td>
	<td class="<cfoutput>#blockClass#</cfoutput>">
		<input class="k-checkbox" type="checkbox" id="homepageShowCollections" name="homepageShowCollections" <cfif homepageSettings.showCollections>checked</cfif>>
		<div id="homepageCollectionPicker" style="margin: 6px 0 0 0;">
			<!--- The chosen collections first, in their saved order (the order on the homepage), then the rest - see the pages above. --->
			<cfset orderedCollections = []>
			<cfloop list="#homepageSettings.collectionIdList#" index="savedCollectionId">
				<cfloop array="#eligibleCollections#" index="pc">
					<cfif pc.pageCollectionId eq savedCollectionId><cfset arrayAppend(orderedCollections, pc)></cfif>
				</cfloop>
			</cfloop>
			<cfloop array="#eligibleCollections#" index="pc">
				<cfif not listFind(homepageSettings.collectionIdList, pc.pageCollectionId)><cfset arrayAppend(orderedCollections, pc)></cfif>
			</cfloop>
			<select id="homepageCollectionId" name="homepageCollectionId" multiple="multiple" style="width: 60%">
				<cfloop array="#orderedCollections#" index="pc">
					<option value="<cfoutput>#pc.pageCollectionId#</cfoutput>" <cfif listFind(homepageSettings.collectionIdList, pc.pageCollectionId)>selected</cfif>><cfoutput>#pc.title#</cfoutput></option>
				</cfloop>
			</select>			
			<div class="homepageOrderBlock" style="display: none;">
				<div class="k-form-hint" style="display: block; margin-top: 8px;">Order on the homepage. Drag to change it.</div>
				<ul class="homepageOrder k-content" id="homepageCollectionOrder"></ul>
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
	<td class="<cfoutput>#blockClass#</cfoutput>"><button id="configureHomepageSubmit" name="configureHomepageSubmit" class="k-button k-primary" type="button">Save</button></td>
  </tr>
</table>
</form>
