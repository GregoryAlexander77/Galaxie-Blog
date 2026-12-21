<!doctype html>
<cfsilent>
<!--- Publishing and taking off the site need Release Posts, or an Author's own post (2026-12-16). --->
<cfset gridRights = application.blog.users.sessionPostRights()>
<!--- Kendo Grid version of ../jsGrid/pages.cfm. The post and page grids are nearly identical (both
	built on getPostsForGrid/updatePostViaKendoGrid/removePostViaKendoGrid) but kept as separate
	templates just like the jsGrid versions are, differing in the showPages/showBlogPosts flags,
	wording, and the fact that pages never prompt to email subscribers on release. --->
<cfscript>
	gridName = "pagesGrid";
	showPages = true;
	showBlogPosts = false;
</cfscript>
</cfsilent>
<html>
<head><cfoutput>
	<script type="text/javascript" src="#application.baseUrl#/assets/libs/dayjs/dayjs.min.js"></script>
	</cfoutput>
	<p><cfif not session.isMobile>All columns are sortable and searchable/filterable. Pages are different than blog posts as they don't have a date and are not placed on the main blog page.<cfif gridRights.release> To release a page, check the Released checkbox and click Save on the toolbar.<cfelse> Your role can change a page but not publish it.</cfif></cfif> Click on a page's title or body to view its details.<cfif gridRights.release> Delete here takes a page off your site; to show it again, open it and uncheck Remove.</cfif><cfif application.blog.users.windowOpens(131)> A page deleted for good from its details can be brought back for 30 days from <a href="javascript:createAdminInterfaceWindow(131);">Deleted posts and pages</a>.</cfif></p>
<cfif gridRights.create><button id="newPageBtn" class="k-button k-primary" type="button" onclick="createAdminInterfaceWindow(24,'newPage');">Create New Page</button></cfif>
</head>

<body>

<div id="<cfoutput>#gridName#</cfoutput>"></div>

<script>
	// The Post column shows a plain-text preview of the post. It used to show the first 125 characters of the raw HTML,
	// unencoded: when that cut landed inside a tag, the broken markup swallowed the next cell and every column after it
	// in that row moved one place left (dates under Post, views under Posted...). DOMParser reads the HTML without
	// running scripts or loading images.
	function postBodyPreview(body) {
		if (!body) { return ""; }
		var text = new DOMParser().parseFromString(removeStrBetween(body, "postData").replace(/</g, " <"), "text/html").body.textContent || "";
		return truncateWithEllipses(text.replace(/\s+/g, " ").trim(), 125);
	}
</script>
<script type="text/x-kendo-template" id="titleTemplate">
	<a href="javascript:createAdminInterfaceWindow(6, #: PostId #);">#: Title #</a># if (data.ReadAccess) { # <i class="fas fa-lock galaxieGridLock" title="#: data.ReadAccess === 'members' ? 'Only signed-in members can read this' : 'Only members in some groups can read this' #" aria-label="#: data.ReadAccess === 'members' ? 'Only signed-in members can read this' : 'Only members in some groups can read this' #"></i># } #
</script>
<cfif not session.isMobile>
<script type="text/x-kendo-template" id="bodyTemplate">
	<a href="javascript:createAdminInterfaceWindow(6, #: PostId #);">#: postBodyPreview(Body) #</a>
</script>
</cfif>

<!--- Delete asks, then deletes at once (2026-10-24). --->
<cfinclude template="deleteCommand.cfm">
<script>
	$(document).ready(function() {

		pagesDs = new kendo.data.DataSource({
			transport: {
				read: {
					url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=getPostsForGrid&gridType=kendo&showPages=<cfoutput>#showPages#</cfoutput>&showBlogPosts=<cfoutput>#showBlogPosts#</cfoutput>&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
					dataType: "json",
					method: "post"
				},
				update: {
					url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=updatePostViaKendoGrid&emailSubscriber=false&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
					dataType: "json",
					method: "post"
				},
				destroy: {
					url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=removePostViaKendoGrid&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
					dataType: "json",
					method: "post"
				},
				parameterMap: function(options, operation) {
					if (operation !== "read" && options.models) {
						return { models: kendo.stringify(options.models) };
					}
				}
			},
			cache: false,
			batch: true,
			pageSize: <cfif session.isMobile>7<cfelse>15</cfif>,
			schema: {
				<!--- Not released: a [CHECK: ...] note is still in it (2026-12-21). Kendo raises its error event for this answer. --->
				errors: function(response) { return response && response.errorMessage; },
				model: {
					id: "PostId",
					fields: {
						PostId: { type: "number", editable: false, nullable: false },
						FullName: { type: "string", editable: false, nullable: true },
						Title: { type: "string", editable: false, nullable: false },
						Body: { type: "string", editable: false, nullable: true },
						BlogSortDate: { type: "string", editable: false, nullable: true },
						DatePosted: { type: "string", editable: false, nullable: true },
						Reads30: { type: "number", editable: false, nullable: true },
						Released: { type: "boolean", editable: true, nullable: false }
					}
				}
			}
		});
		<!--- Note: pages never prompt to email subscribers on release (emailSubscriber=false above), same as the jsGrid version. --->

		pagesDs.bind("error", function(e) {
			if (e.errors) {
				pagesDs.cancelChanges();
				kendo.ui.ExtAlertDialog.show({ title: "Not published", message: e.errors, icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" });
			}
		});

		galaxieGridKeepRow(pagesDs);
		$("#<cfoutput>#gridName#</cfoutput>").kendoGrid({
			dataSource: pagesDs,
			editable: <cfoutput>#gridRights.release ? "true" : "false"#</cfoutput>,
			<cfif gridRights.release>toolbar: ["save", "cancel"],</cfif>
			excel: {
				fileName: "pages.xlsx",
				filterable: true,
				allPages: true
			},
			<cfif session.isMobile>mobile: true,</cfif>
			height: 725,
			navigatable: true,
			filterable: true,
			sortable: { mode: "multiple", allowUnsort: true, showIndexes: true },
			pageable: { pageSizes: [10,20,50,100,"All"], refresh: true },
			groupable: true,
			selectable: "<cfif session.isMobile>cell<cfelse>multiple cell</cfif>",
			allowCopy: true,
			reorderable: true,
			resizable: true,
			columnMenu: true,
			columns: [{
				field: "PostId",
				title: "I.D.",
				hidden: true,
				filterable: false
			}, {
				field: "FullName",
				title: "Author",
				filterable: true,
				width: "<cfif session.isMobile>25<cfelse>10</cfif>%"
			}, {
				field: "Title",
				title: "Title",
				filterable: true,
				width: "<cfif session.isMobile>45<cfelse>21</cfif>%",
				template: kendo.template($("#titleTemplate").html())
			<cfif not session.isMobile>}, {
				field: "Body",
				title: "Page",
				filterable: true,
				width: "<cfif session.isMobile>28<cfelse>20</cfif>%",
				template: kendo.template($("#bodyTemplate").html())
			}, {
				field: "BlogSortDate",
				title: "Sort Date",
				filterable: true,
				width: "<cfif session.isMobile>8<cfelse>14</cfif>%",
				template: "#= BlogSortDate ? dayjs(BlogSortDate).format('MM/DD/YYYY h:mm A') : '' #"
			}, {
				field: "DatePosted",
				title: "Posted",
				filterable: true,
				width: "<cfif session.isMobile>8<cfelse>14</cfif>%",
				template: "#= DatePosted ? dayjs(DatePosted).format('MM/DD/YYYY h:mm A') : '' #"
			}, {
				<!--- People's reads in the last 30 days (2026-10-24); it was lifetime views a month, bots included. --->
				field: "Reads30",
				title: "Reads (30 days)",
				filterable: true,
				width: "<cfif session.isMobile>7<cfelse>8</cfif>%"</cfif>
			}, {
				field: "Released",
				<cfif session.isMobile>headerTemplate: '<i class="fas fa-thumbs-up"></i>',<cfelse>title: "Released",</cfif>
				filterable: true,
				width: "<cfif session.isMobile>15<cfelse>7</cfif>%"
			}, {
				command: [$.extend(galaxieGridDeleteCommand("page", ["Title"], "It is taken off your site. To show it again, open it and uncheck Remove."), { attr: 'title="Take this page off your site"' })],
				hidden: <cfoutput>#gridRights.release ? "false" : "true"#</cfoutput>,
				title: "&nbsp;",
				width: "<cfif session.isMobile>15<cfelse>7</cfif>%"
			}]
		});

	});//document ready
</script>

</body>
</html>
