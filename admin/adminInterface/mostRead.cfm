<!--- Most read (window 124, 11-07, owner: "the 2nd (most read) card ... open up a grid that shows the results"), from the admin home's
Most read card: every post read in the last 7 days, most read first, with its reads this week and in the last 30 days, people only
(AdminHome.cfc getMostRead, counted as the card counts them). Click a post to see its visits in the Visitor Log.
2026-12-13 (owner): a grid, like Traffic Sources (Where they came from): the Kendo grid when the blog has Kendo's commercial
license, jsGrid otherwise, sorted and paged in the browser (a week's posts are few). --->
<cfsilent>
<cfscript>
	mrRows = application.blog.getAdminHome().getMostRead();
	mrData = [];
	for (mrRow in mrRows) {
		arrayAppend(mrData, { "postId": val(mrRow.postId), "title": toString(mrRow.title), "isPage": javaCast("boolean", mrRow.isPage), "week": val(mrRow.week), "month": val(mrRow.month) });
	}
	blockClass = HtmlUtilsObj.getKendoClass('');
</cfscript>
</cfsilent>
<cfoutput>
<cfif not application.kendoCommercial>
	<link type="text/css" rel="stylesheet" href="#application.baseUrl#/assets/libs/jsGrid/jsgrid.min.css" />
	<cfinclude template="#application.baseUrl#/assets/libs/jsGrid/kendoThemeCss.cfm">
	<script type="text/javascript" src="#application.baseUrl#/assets/libs/jsGrid/jsgrid.min.js"></script>
</cfif>
<table class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0">
	<tr><td class="#blockClass#">Every post read in the last 7 days, by people (bots left out), most read first. Click a heading to sort, or a post to see its visits in the Visitor Log.</td></tr>
</table>
</cfoutput>
<!--- The most read posts chart from Statistics above the grid (2026-12-26, owner: "should we make everything consistent", then "yes"): a post
opens its reads over the week and its readers, in the same details window. --->
<cfif application.blog.users.windowOpens(138)>
	<cfset statsEmbedOnly = "posts">
	<cfset statsEmbedDays = 7>
	<cfinclude template="statisticsEmbed.cfm">
</cfif>
<cfoutput>
<div id="mostReadGrid" style="margin-top: 8px;"></div>
</cfoutput>
<script>
	$(document).ready(function () {
		var mostReadRows = <cfoutput>#serializeJson(mrData)#</cfoutput>;
		function mostReadText(value) { return $("<div></div>").text(value == null ? "" : String(value)).html(); }
		function mostReadPost(item) {
			return '<a href="javascript:createAdminInterfaceWindow(48, 0, 0, ' + Number(item.postId) + ');" title="See its visits in the Visitor Log">' + mostReadText(item.title) + "</a>" + (item.isPage ? ' <span class="k-form-hint">(page)</span>' : "");
		}
	<cfif application.kendoCommercial>
		$("#mostReadGrid").kendoGrid({
			dataSource: new kendo.data.DataSource({
				data: mostReadRows,
				pageSize: 25,
				sort: { field: "week", dir: "desc" },
				schema: { model: { fields: { postId: { type: "number" }, title: { type: "string" }, isPage: { type: "boolean" }, week: { type: "number" }, month: { type: "number" } } } }
			}),
			<cfif session.isMobile>mobile: true,</cfif>
			sortable: true,
			filterable: true,
			pageable: { pageSizes: [25, 50, 100] },
			noRecords: { template: "No reads yet this week." },
			resizable: true,
			columns: [
				{ field: "title", title: "Post", width: "<cfif session.isMobile>50<cfelse>64</cfif>%", template: function (item) { return mostReadPost(item); } },
				{ field: "week", title: "This week", width: "<cfif session.isMobile>25<cfelse>18</cfif>%", filterable: false, attributes: { style: "text-align: right" }, headerAttributes: { style: "text-align: right" } },
				{ field: "month", title: "Last 30 days", width: "<cfif session.isMobile>25<cfelse>18</cfif>%", filterable: false, attributes: { style: "text-align: right" }, headerAttributes: { style: "text-align: right" } }
			]
		});
	<cfelse>
		var pageWidth = $("#mostReadGrid").parent().width() - 60;
		mostReadRows.sort(function (a, b) { return b.week - a.week; });
		$("#mostReadGrid").jsGrid({
			width: "100%",
			sorting: true,
			paging: true,
			pageSize: 25,
			noDataContent: "No reads yet this week.",
			data: mostReadRows,
			fields: [
				{ name: "title", title: "Post", type: "text", width: pageWidth * (<cfif session.isMobile>50<cfelse>64</cfif> / 100), itemTemplate: function (value, item) { return mostReadPost(item); } },
				{ name: "week", title: "This week", type: "number", width: pageWidth * (<cfif session.isMobile>25<cfelse>18</cfif> / 100) },
				{ name: "month", title: "Last 30 days", type: "number", width: pageWidth * (<cfif session.isMobile>25<cfelse>18</cfif> / 100) }
			]
		});
	</cfif>
	});
</script>
