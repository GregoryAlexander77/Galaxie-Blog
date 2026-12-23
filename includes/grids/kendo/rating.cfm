<!--- Reaction Log (2026-11-20): the Delete button only shows to people the server lets delete (EditComment, EditPost, ReleasePost), so nobody gets a button that fails. --->
<cfset canDeleteReactions = structKeyExists(session, "capabilityList") and (listFindNoCase(session.capabilityList, "EditComment") or listFindNoCase(session.capabilityList, "EditPost") or listFindNoCase(session.capabilityList, "ReleasePost")) ? "true" : "false">
<!doctype html>
<cfsilent>
<!--- Kendo Grid version of ../jsGrid/rating.cfm -- votes/reactions grid. Read only except for a
	delete (remove vote) action. There is no dedicated *ViaKendoGrid delete endpoint for reactions,
	so this reuses the existing deleteReactionViaJsGrid endpoint directly (it just needs postRatingId
	+ csrfToken, which works fine called from either grid library) via a custom command button
	instead of Kendo's built in destroy transport, using the same ExtYesNoDialog confirm pattern
	used elsewhere in this app rather than jsGrid's deleteConfirm option. --->
<cfscript>
	gridName = "ratingGrid";
	param name="pageTitle" default="" type="string";
	getUrl = application.baseUrl & '/api/Comments.cfc?method=getReactionsForGrid&gridType=kendo';
	if (structKeyExists(URL, "optArgs") and isNumeric(URL.optArgs) and URL.optArgs gt 0) {
		getUrl = getUrl & '&ipAddressId=' & URL.optArgs;
		pageTitle = "Reactions By IP";
	}
	getUrl = getUrl & '&csrfToken=' & csrfToken;
</cfscript>
</cfsilent>
<html>
<head><cfoutput>
	<script type="text/javascript" src="#application.baseUrl#/assets/libs/dayjs/dayjs.min.js"></script>
	</cfoutput>
	<cfif len(pageTitle)><h2><cfoutput>#pageTitle#</cfoutput></h2></cfif>
	<p>Every like and dislike visitors gave your posts, newest first, with the post and the visitor's IP address. To remove a vote you don't trust, such as a run of them from one IP address, click the delete icon on its row. All columns can be sorted and filtered.</p>
</head>

<body>

<div id="<cfoutput>#gridName#</cfoutput>"></div>

<script type="text/x-kendo-template" id="anonymousUserIdTemplate">
	<a href="javascript:createAdminInterfaceWindow(63, #: AnonymousUserId #);">#: AnonymousUserId #</a>
</script>
<script type="text/x-kendo-template" id="ipAddressTemplate">
	<a href="https://www.ipalyzer.com/#: IpAddress #" target="_blank" rel="noopener noreferrer">#: IpAddress #</a>
</script>
<script type="text/x-kendo-template" id="titleTemplate">
	<a href="javascript:createAdminInterfaceWindow(6, #: PostId #);">#: Title #</a>
</script>
<cfif not session.isMobile>
<script type="text/x-kendo-template" id="httpUserAgentTemplate">
	<a href="https://gs.statcounter.com/detect?useragent=#: HttpUserAgent #" target="_blank" rel="noopener noreferrer">#: HttpUserAgent #</a>
</script>
</cfif>

<script>
	function deleteReaction(postRatingId) {
		$.when(kendo.ui.ExtYesNoDialog.show({ title: "Confirm Delete", message: "Do you really want to delete this reaction?", icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })
		).done(function(response) {
			if (response['button'] == 'Yes') {
				$.ajax({
					type: "post",
					url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Comments.cfc?method=deleteReactionViaJsGrid&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
					data: { postRatingId: postRatingId },
					dataType: "json",
					cache: false
				}).then(function(result) {
					ratingDs.read();
				}).fail(function(jqXHR, textStatus, error) {
					if (jqXHR.status === 403) {
						createLoginWindow();
					} else {
						$.when(kendo.ui.ExtAlertDialog.show({ title: "Error while consuming the deleteReactionViaJsGrid function", message: error, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })
							).done(function() {});
					}
				});
			}
		});
	}

	$(document).ready(function() {

		ratingDs = new kendo.data.DataSource({
			transport: {
				read: {
					url: "<cfoutput>#getUrl#</cfoutput>",
					dataType: "json",
					method: "post"
				}
			},
			cache: false,
			pageSize: <cfif session.isMobile>7<cfelse>15</cfif>,
			schema: {
				model: {
					id: "PostRatingId",
					fields: {
						PostRatingId: { type: "number", editable: false, nullable: false },
						AnonymousUserId: { type: "number", editable: false, nullable: true },
						IpAddress: { type: "string", editable: false, nullable: true },
						Title: { type: "string", editable: false, nullable: true },
						PostId: { type: "number", editable: false, nullable: true },
						HttpUserAgent: { type: "string", editable: false, nullable: true },
						Helpful: { type: "boolean", editable: false, nullable: true },
						UnHelpful: { type: "boolean", editable: false, nullable: true },
						Date: { type: "string", editable: false, nullable: false }
					}
				}
			}
		});

		$("#<cfoutput>#gridName#</cfoutput>").kendoGrid({
			dataSource: ratingDs,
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
				field: "AnonymousUserId",
				title: "UserId",
				filterable: true,
				width: "<cfif session.isMobile>15<cfelse>8</cfif>%",
				template: kendo.template($("#anonymousUserIdTemplate").html())
			}, {
				field: "IpAddress",
				title: "IP Address",
				filterable: true,
				width: "<cfif session.isMobile>20<cfelse>11</cfif>%",
				template: kendo.template($("#ipAddressTemplate").html())
			}, {
				field: "Title",
				title: "Post",
				filterable: true,
				width: "<cfif session.isMobile>25<cfelse>22</cfif>%",
				template: kendo.template($("#titleTemplate").html())
			<cfif not session.isMobile>}, {
				field: "HttpUserAgent",
				title: "User Agent",
				filterable: true,
				width: "<cfif session.isMobile>25<cfelse>29</cfif>%",
				template: kendo.template($("#httpUserAgentTemplate").html())</cfif>
			}, {
				field: "Helpful",
				title: "Like",
				filterable: true,
				width: "<cfif session.isMobile>10<cfelse>6</cfif>%",
				template: "#= Helpful ? (window.galaxieT ? galaxieT('js.buttonYes') : 'Yes') : (window.galaxieT ? galaxieT('js.buttonNo') : 'No') #"
			}, {
				field: "UnHelpful",
				title: "Dislike",
				filterable: true,
				width: "<cfif session.isMobile>10<cfelse>7</cfif>%",
				template: "#= UnHelpful ? (window.galaxieT ? galaxieT('js.buttonYes') : 'Yes') : (window.galaxieT ? galaxieT('js.buttonNo') : 'No') #"
			}, {
				field: "Date",
				title: "Date",
				filterable: true,
				width: "<cfif session.isMobile>20<cfelse>12</cfif>%",
				template: "#= dayjs(Date).format('MM/DD/YYYY h:mm A') #"
			}, {
				command: [{
					name: "destroy",
					text: "",
					attr: 'title="Delete this reaction" aria-label="Delete this reaction"',
					click: function(e) {
						e.preventDefault();
						var row = $(e.target).closest("tr");
						var item = this.dataItem(row);
						deleteReaction(item.PostRatingId);
					}
				}],
				hidden: <cfoutput>#canDeleteReactions eq "true" ? "false" : "true"#</cfoutput>,
				title: "&nbsp;",
				width: "<cfif session.isMobile>10<cfelse>5</cfif>%"
			}]
		});

	});//document ready
</script>

</body>
</html>
