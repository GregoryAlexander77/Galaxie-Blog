<!DOCTYPE html>
<cfsilent>
<!--- Kendo Grid version of ../jsGrid/comments.cfm -- editable (Approved checkbox, batch saved via the
	toolbar save button) with a delete/destroy command and an "edit" command that opens the full
	comment detail window. Reuses the existing updateCommentViaKendoGrid / deleteCommentViaKendoGrid
	endpoints that were already built for this grid. Cleaned up from the prior draft of this file:
	switched application.blog.getRootUrl() to application.baseUrl (the convention used everywhere
	else in this app), and added the csrfToken that was missing from the read/update/destroy URLs
	(without it, updateCommentViaKendoGrid/deleteCommentViaKendoGrid would always fail their
	"Invalid token" check). Also dropped the recentComments/allComments URL.optArgs branch -- the
	jsGrid twin never uses it either (case 1 in adminInterface.cfm never passes optArgs here), so it
	was dead, unreachable logic that risked an undefined-variable error if optArgs was ever absent. --->
<cfset gridName = "commentsGrid">
</cfsilent>
<html>
<head><cfoutput>
	<script type="text/javascript" src="#application.baseUrl#/assets/libs/dayjs/dayjs.min.js"></script>
	</cfoutput>
	<p>All columns are sortable and searchable/filterable. Check/uncheck Approved and click Save on the toolbar to approve or unapprove comments (in bulk if you like). Click View to see the full comment and post details, Edit to fix a typo, a code block or a link in it, Delete to remove a comment right away, or Reply to answer it.<cfif not session.isMobile> Open shows the comment on its post, in a new tab.</cfif> Comments from people on your <a href="javascript:createAdminInterfaceWindow(125);">Trusted Commenters</a> list appear without waiting for approval.</p>
</head>
<body>

<cfset exportUrl = application.baseUrl & '/api/Comments.cfc?method=exportComments&csrfToken=' & csrfToken>
<cfinclude template="../exportButton.cfm">
<div id="<cfoutput>#gridName#</cfoutput>"></div>

<script type="text/x-kendo-template" id="postTemplate">
<cfif session.isMobile>
	<a href="javascript:createAdminInterfaceWindow(2, #: CommentId #);" rel="noopener noreferrer">#: PostTitle #</a>
<cfelse>
	<a href="javascript:createAdminInterfaceWindow(6, #: PostId #);" rel="noopener noreferrer">#: PostTitle #</a>
</cfif>
</script>

<cfsilent><!--- The comment is shown as plain text, HTML-encoded by #: # (2026-12-19). It used to be rendered as HTML with #= #, so markup in an edited comment (such as an image with an onerror handler) ran for every admin who opened this grid. ---></cfsilent>
<script type="text/x-kendo-template" id="commentTemplate">
	<a href="javascript:createAdminInterfaceWindow(2, #: CommentId #);" rel="noopener noreferrer">#: truncateWithEllipses(commentPreviewText(Comment), <cfif session.isMobile>25<cfelse>200</cfif>) #</a>
</script>

<!--- Open (2026-12-21, owner: a way to get to the comment itself): the comment on its post, in a new tab. CommentLink is empty when visitors can't see the comment (models/services/Comments.cfc getShownLink). The mousedown stays out of the grid: the grid scrolls a row that is partly out of view, and the click then missed the button. --->
<script type="text/x-kendo-template" id="commentLinkTemplate">
	# if (CommentLink) { #<a class="k-button normalFontWeight" href="#: CommentLink #" target="_blank" rel="noopener" onmousedown="event.stopPropagation()" title="See this comment on its post, in a new tab"><i class="fas fa-external-link-alt" style="margin-right: 7px"></i>Open</a># } else { #<span title="Visitors can't see this comment: it isn't approved, or its post isn't showing it">Not showing</span># } #
</script>

<script>
	<!--- Strip out embedded iframes/images/galleries before truncating, same as the jsGrid version's cleanCommentString. --->
	function cleanCommentString(str) {
		var str = removeStrBetween(str, 'iframe');
		var str = removeStrBetween(str, "img");
		return removeStrBetween(str, "gallery");
	}

	<!--- The comment's text without its markup. DOMParser builds a document that is never shown, so nothing in the comment runs or loads, and a visitor's encoded comment (&lt;b&gt;) comes back as the characters they typed. --->
	function commentPreviewText(str) {
		var doc = new DOMParser().parseFromString(cleanCommentString(str || ""), "text/html");
		return $.trim(doc.body.textContent || "");
	}

	$(document).ready(function() {

		commentsDs = new kendo.data.DataSource({
			transport: {
				read: {
					url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Comments.cfc?method=getCommentsForGrid&gridType=kendo&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
					dataType: "json",
					method: "post"
				},
				update: {
					url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Comments.cfc?method=updateCommentViaKendoGrid&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
					dataType: "json",
					method: "post"
				},
				destroy: {
					url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Comments.cfc?method=deleteCommentViaKendoGrid&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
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
				model: {
					id: "CommentId",
					fields: {
						CommentId: { type: "number", editable: false, nullable: false },
						CommenterFullName: { type: "string", editable: false, nullable: false },
						PostTitle: { type: "string", editable: false, nullable: true },
						PostId: { type: "number", editable: false, nullable: true },
						<!--- Note: the date coming from the ColdFusion HQL query (hibernate) is not an actual date, it's a string. --->
						DatePosted: { type: "string", editable: false, nullable: false },
						Comment: { type: "string", editable: false, nullable: false },
						CommentLink: { type: "string", editable: false, nullable: false },
						Approved: { type: "boolean", editable: true, nullable: false }
					}
				}
			},
			<!--- After Save, so Open follows what was approved or unapproved. --->
			sync: function() { this.read(); }
		});

		$("#<cfoutput>#gridName#</cfoutput>").kendoGrid({
			dataSource: commentsDs,
			editable: true,
			toolbar: ["save", "cancel"],
			excel: {
				fileName: "comments.xlsx",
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
				field: "CommentId",
				title: "I.D.",
				hidden: true,
				filterable: false
			}, {
				field: "CommenterFullName",
				title: "Name",
				filterable: true,
				width: "<cfif session.isMobile>30<cfelse>15</cfif>%"
			<cfif not session.isMobile>}, {
				field: "PostTitle",
				title: "Post",
				filterable: true,
				width: "<cfif session.isMobile>20<cfelse>20</cfif>%",
				template: kendo.template($("#postTemplate").html())
			}, {
				field: "DatePosted",
				title: "Date",
				filterable: true,
				width: "<cfif session.isMobile>10<cfelse>13</cfif>%",
				template: "#= dayjs(DatePosted).format('MM/DD/YYYY h:mm A') #"</cfif>
			}, {
				field: "Comment",
				title: "Comment",
				filterable: true,
				width: "<cfif session.isMobile>45<cfelse>28</cfif>%",
				template: kendo.template($("#commentTemplate").html())
			}, {
				field: "Approved",
				<cfif session.isMobile>headerTemplate: '<i class="far fa-thumbs-up"></i>',<cfelse>title: "Approved",</cfif>
				filterable: true,
				width: "<cfif session.isMobile>15<cfelse>9</cfif>%"
			<cfif not session.isMobile>}, {
				field: "CommentLink",
				title: "On the post",
				filterable: false,
				sortable: false,
				groupable: false,
				width: "145px",
				template: kendo.template($("#commentLinkTemplate").html())</cfif>
			}, {
				command: [
					{ name: "edit", iconClass: "k-icon k-i-edit", text: "View", attr: 'title="Read, approve or edit this comment"', click: showCommentDetails },
					<!--- Edit (2026-12-12, owner: a way to edit comments): the comment's text in the Markdown comment editor, so it keeps its
					formatting (assets/js/galaxieCommentEdit.js, includes/windows/editComment.cfm). View still has everything else. --->
					{ name: "editText", iconClass: "k-icon k-i-pencil", text: "Edit", attr: 'title="Change what this comment says (a typo, a code block, a link)"', click: editCommentText },
					<!--- Not Kendo's own "destroy": the grid is in batch mode (for approving several comments with Save), so destroy
					only queued the delete until Save was clicked - the row vanished, but the comment came back on the next visit
					(2026-10-14). This deletes at once. --->
					{ name: "deleteNow", iconClass: "k-icon k-i-close", text: "Delete", attr: 'title="Delete this comment"', click: deleteCommentNow },
					<!--- Reply (2026-11-07): the admin answers the comment in its own window (126). --->
					{ name: "replyNow", iconClass: "k-icon k-i-undo", text: "Reply", attr: 'title="Reply to this comment"', click: replyToComment }
				],
				title: "&nbsp;",
				width: "<cfif session.isMobile>10<cfelse>310</cfif>px"
			}]
		});

	});//document ready

	function replyToComment(e) {
		e.preventDefault();
		var dataItem = this.dataItem($(e.currentTarget).closest("tr"));
		createAdminInterfaceWindow(126, dataItem['CommentId']);
	}

	<!--- Edit (2026-12-12): galaxieCommentEdit.js is loaded the first time it's needed (the post pages load it themselves). --->
	function editCommentText(e) {
		e.preventDefault();
		var dataItem = this.dataItem($(e.currentTarget).closest("tr"));
		var grid = this;
		var open = function () {
			window.galaxieCommentEdit.open(dataItem['CommentId'], "admin", function (answer) {
				<!--- Not while Approved changes wait for Save: read() would drop them. --->
				if (answer && answer.success && answer.message !== "Nothing changed." && !grid.dataSource.hasChanges()) { grid.dataSource.read(); }
			});
		};
		if (window.galaxieCommentEdit) { open(); return; }
		var script = document.createElement("script");
		script.src = "<cfoutput>#application.baseUrl#</cfoutput>/assets/js/galaxieCommentEdit.js?v=<cfoutput>#dateTimeFormat(getFileInfo(expandPath(application.baseUrl & "/assets/js/galaxieCommentEdit.js")).lastModified, "yyyymmddHHnnss")#</cfoutput>";
		script.setAttribute("data-url", "<cfoutput>#encodeForJavaScript(application.apiUrl & '/Comments.cfc')#</cfoutput>");
		script.setAttribute("data-base", "<cfoutput>#encodeForJavaScript(application.baseUrl)#</cfoutput>");
		script.onload = open;
		document.head.appendChild(script);
	}

	function showCommentDetails(e) {
		e.preventDefault();
		var dataItem = this.dataItem($(e.currentTarget).closest("tr"));
		createAdminInterfaceWindow(2, dataItem['CommentId']);
	}

	<!--- Deletes one comment right away (after asking), and takes its row out of the grid without marking anything as
	unsaved, so pending Approved changes still wait for Save. Uses the same endpoint as before. --->
	function deleteCommentNow(e) {
		e.preventDefault();
		var grid = this;
		var dataItem = grid.dataItem($(e.currentTarget).closest("tr"));
		$.when(kendo.ui.ExtYesNoDialog.show({
			title: "Delete this comment?",
			message: "Delete the comment by " + kendo.htmlEncode(dataItem.CommenterFullName || "this visitor") + "? It is removed from the post.",
			icon: "k-ext-warning",
			width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>",
			height: "215px"
		})).done(function(response) {
			if (response['button'] != 'Yes') { return; }
			$.ajax({
				type: "post",
				url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Comments.cfc?method=deleteCommentViaKendoGrid&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
				data: { models: kendo.stringify([{ CommentId: dataItem.CommentId }]) },
				dataType: "json",
				cache: false
			}).done(function() {
				grid.dataSource.pushDestroy(dataItem);
			}).fail(function(jqXHR, textStatus, error) {
				if (jqXHR.status === 403) {
					createLoginWindow();
				} else {
					$.when(kendo.ui.ExtAlertDialog.show({ title: "Could not delete the comment", message: error, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }));
				}
			});
		});
	}
</script>

<!--- Live updates (2026-11-07): the grid reloads itself when a comment comes in or changes (assets/js/galaxiePulse.js), except
while it has changes that aren't saved yet. Stops listening when the window closes. --->
<cfset gridLiveUpdates = application.blog.visitors.getLiveUpdates()>
<cfif gridLiveUpdates.on>
<script>
	(function () {
		function listen() {
			if (!window.galaxiePulse) { return; }
			if (!galaxiePulse.isOn()) { galaxiePulse.init({ url: "<cfoutput>#application.baseUrl#</cfoutput>/api/pulse.cfm", seconds: <cfoutput>#gridLiveUpdates.seconds#</cfoutput> }); }
			var stop = galaxiePulse.subscribe("comments", function () {
				var grid = $("#commentsGrid");
				if (!grid.length || !grid.is(":visible")) { stop(); return; }
				if (grid.data("kendoGrid") && grid.data("kendoGrid").dataSource.hasChanges()) { return; }
				try { grid.data("kendoGrid").dataSource.read(); } catch (e) {}
			});
		}
		if (window.galaxiePulse) { listen(); return; }
		var s = document.createElement("script");
		s.src = "<cfoutput>#application.baseUrl#</cfoutput>/assets/js/galaxiePulse.js";
		s.onload = listen;
		document.head.appendChild(s);
	})();
</script>
</cfif>

</body>
</html>
