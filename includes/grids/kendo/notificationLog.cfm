<!doctype html>
<cfsilent>
<!--- Kendo Grid version of ../jsGrid/notificationLog.cfm (2026-11-16, owner): the Notification Log (window 128), every notification
sent in the last 90 days. Read-only; Kendo filters and sorts in the browser (ProxyController getNotificationLogForGrid, NotificationLog.cfc). --->
<cfset gridName = "notificationLogGrid">
<cfparam name="pageTitle" default="" type="string">
<cfset getUrl = application.baseUrl & '/common/cfc/ProxyController.cfc?method=getNotificationLogForGrid&gridType=kendo&csrfToken=' & csrfToken>
<cfset exportUrl = application.baseUrl & '/common/cfc/ProxyController.cfc?method=exportNotificationLog&csrfToken=' & csrfToken>
</cfsilent>
<html>
<head><cfoutput>
	<script type="text/javascript" src="#application.baseUrl#/common/libs/dayjs/dayjs.min.js"></script>
	</cfoutput>
	<p>Every notification the blog sent in the last 90 days, newest first: who it was for, the words they saw, and who caused it. A notification only shows on pages that are open at the time, so "Sent to open pages" means it went out, not that someone saw it. Hover over a status to see the page that caused it. All columns can be sorted and filtered.</p>
</head>

<body>

<cfinclude template="../exportButton.cfm">
<div id="<cfoutput>#gridName#</cfoutput>"></div>

<script>
	$(document).ready(function() {

		var notificationLogDs = new kendo.data.DataSource({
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
					id: "NotificationLogId",
					fields: {
						NotificationLogId: { type: "number", editable: false },
						Sent: { type: "date", editable: false },
						Audience: { type: "string", editable: false },
						SentTo: { type: "string", editable: false },
						Kind: { type: "string", editable: false },
						Title: { type: "string", editable: false },
						Message: { type: "string", editable: false },
						Cause: { type: "string", editable: false },
						Status: { type: "string", editable: false },
						Page: { type: "string", editable: false }
					}
				}
			}
		});

		$("#<cfoutput>#gridName#</cfoutput>").kendoGrid({
			dataSource: notificationLogDs,
			<cfif session.isMobile>mobile: true,</cfif>
			height: 725,
			filterable: true,
			sortable: { mode: "multiple", allowUnsort: true, showIndexes: true },
			pageable: { pageSizes: [10,20,50,100,"All"], refresh: true },
			groupable: true,
			reorderable: true,
			resizable: true,
			columnMenu: true,
			columns: [{
				field: "Sent",
				title: "Sent",
				width: "<cfif session.isMobile>25<cfelse>13</cfif>%",
				template: "#= dayjs(Sent).format('MM/DD/YYYY h:mm A') #"
			<cfif not session.isMobile>}, {
				field: "Audience",
				title: "For",
				width: "7%"</cfif>
			}, {
				field: "SentTo",
				title: "Sent to",
				width: "<cfif session.isMobile>30<cfelse>17</cfif>%"
			<cfif not session.isMobile>}, {
				field: "Kind",
				title: "Kind",
				width: "10%"</cfif>
			}, {
				field: "Message",
				title: "Notification",
				width: "<cfif session.isMobile>45<cfelse>38</cfif>%",
				<!--- The title in bold, then the words; who caused it on hover. --->
				template: function (r) {
					return '<span title="' + kendo.htmlEncode(r.Cause ? "Caused by " + r.Cause : "") + '"><b>' + kendo.htmlEncode(r.Title || "") + '</b> ' + kendo.htmlEncode(r.Message || "") + '</span>';
				}
			<cfif not session.isMobile>}, {
				field: "Status",
				title: "Status",
				width: "15%",
				<!--- One that couldn't be shown in amber; the page that caused it on hover. --->
				template: function (r) {
					var style = /^Not shown/.test(r.Status || "") ? ' style="color:#b45309;font-weight:bold"' : "";
					return '<span' + style + ' title="' + kendo.htmlEncode(r.Page ? "From " + r.Page : "") + '">' + kendo.htmlEncode(r.Status || "") + '</span>';
				}</cfif>
			}]
		});

	});//document ready
</script>

</body>
</html>
