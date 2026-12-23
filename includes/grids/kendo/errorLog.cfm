<!--- Error Log (2026-11-20): the Delete button only shows to people the server lets delete (ReleasePost), so nobody gets a button that fails. --->
<cfset canDeleteErrors = structKeyExists(session, "capabilityList") and (listFindNoCase(session.capabilityList, "ReleasePost")) ? "true" : "false">
<!doctype html>
<cfsilent>
<!--- Kendo Grid version of ../jsGrid/errorLog.cfm. Every field is read only (the jsGrid twin
	declares IsBot as "editing: true" but never wires up a controller.updateItem handler and no
	update endpoint exists in ProxyController.cfc for it, so that flag has never actually been
	functional -- this grid replicates what the jsGrid version actually does today, not the
	vestigial edit flag) except for row deletion, via the destroy command column and
	deleteErrorLogViaKendoGrid.
	You can view this in a couple of ways: normally it shows every error, or -- when opened as
	createAdminInterfaceWindow(59, ipAddressId) -- it's filtered down to just that IP's errors. --->
<cfscript>
	gridName = "errorLogGrid";
	param name="pageTitle" default="" type="string";
	getUrl = application.baseUrl & '/api/Visitors.cfc?method=getErrorLogForGrid&gridType=kendo';
	if (structKeyExists(URL, "optArgs") and isNumeric(URL.optArgs) and URL.optArgs gt 0) {
		getUrl = getUrl & '&ipAddressId=' & URL.optArgs;
		pageTitle = "Error Log By IP";
	}
	getUrl = getUrl & '&csrfToken=' & csrfToken;
	// Export to Excel (5.0.x, 2026-10-31, owner): the same rows as the grid, as an .xlsx file (ProxyController exportErrorLog).
	exportUrl = application.baseUrl & '/api/Visitors.cfc?method=exportErrorLog&csrfToken=' & csrfToken;
	if (structKeyExists(URL, "optArgs") and isNumeric(URL.optArgs) and URL.optArgs gt 0) {
		exportUrl = exportUrl & '&ipAddressId=' & URL.optArgs;
	}
</cfscript>
</cfsilent>
<html>
<head><cfoutput>
	<script type="text/javascript" src="#application.baseUrl#/assets/libs/dayjs/dayjs.min.js"></script>
	</cfoutput>
	<cfif len(pageTitle)><h2><cfoutput>#pageTitle#</cfoutput></h2></cfif>
	<p>Every error your site ran into, newest first: the page, the message and the visitor's IP address. Errors are kept for as long as Blog Options &gt; Logging says (one year unless you change it); this window shows the newest 10,000, and the rest are still in the database. Click an ID to see the error's details, or an IP address to see every error from it. All columns can be sorted and filtered.</p>
</head>

<body>

<cfinclude template="../exportButton.cfm">
<div id="<cfoutput>#gridName#</cfoutput>"></div>

<script type="text/x-kendo-template" id="errorIdTemplate">
	<a href="javascript:createAdminInterfaceWindow(60, #: ErrorLogId #);">#: ErrorLogId #</a>
</script>
<cfif not session.isMobile>
<script type="text/x-kendo-template" id="ipAddressTemplate">
	<a href="javascript:createAdminInterfaceWindow(59, #: IpAddressId #);">#: IpAddress #</a>
</script>
</cfif>

<!--- Delete asks, then deletes at once (2026-10-24). --->
<cfinclude template="deleteCommand.cfm">
<script>
	$(document).ready(function() {

		errorLogDs = new kendo.data.DataSource({
			transport: {
				read: {
					url: "<cfoutput>#getUrl#</cfoutput>",
					dataType: "json",
					method: "post"
				},
				destroy: {
					url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Visitors.cfc?method=deleteErrorLogViaKendoGrid&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
					dataType: "json",
					method: "post"
				},
				parameterMap: function(options, operation) {
					if (operation === "destroy") {
						return { models: kendo.stringify([options]) };
					}
				}
			},
			<!--- A delete that failed (2026-11-20): say so, and read the list again so the row comes back. --->
			error: function (e) {
				if (e.xhr && e.xhr.status === 403) { createLoginWindow(); return; }
				kendo.ui.ExtAlertDialog.show({ title: "Error deleting error log entry", message: "The error log entry could not be deleted.", icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" });
				var ds = this;
				setTimeout(function () { ds.read(); }, 50);
			},
			cache: false,
			pageSize: <cfif session.isMobile>7<cfelse>15</cfif>,
			schema: {
				model: {
					id: "ErrorLogId",
					fields: {
						ErrorLogId: { type: "number", editable: false, nullable: false },
						ErrorMessage: { type: "string", editable: false, nullable: false },
						IpAddress: { type: "string", editable: false, nullable: true },
						IpAddressId: { type: "number", editable: false, nullable: true },
						NumErrors: { type: "number", editable: false, nullable: true },
						Resolved: { type: "string", editable: false, nullable: true },
						IsBot: { type: "boolean", editable: false, nullable: true },
						Date: { type: "string", editable: false, nullable: false }
					}
				}
			}
		});

		$("#<cfoutput>#gridName#</cfoutput>").kendoGrid({
			dataSource: errorLogDs,
			editable: true,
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
				field: "ErrorLogId",
				title: "Error Id",
				filterable: true,
				width: "<cfif session.isMobile>8<cfelse>6</cfif>%",
				template: kendo.template($("#errorIdTemplate").html())
			}, {
				field: "ErrorMessage",
				title: "Error Message",
				filterable: true,
				width: "<cfif session.isMobile>62<cfelse>42</cfif>%"
			<cfif not session.isMobile>}, {
				field: "IpAddress",
				title: "IP Address",
				filterable: true,
				width: "<cfif session.isMobile>12<cfelse>11</cfif>%",
				template: kendo.template($("#ipAddressTemplate").html())
			}, {
				field: "NumErrors",
				title: "Hits",
				filterable: true,
				width: "<cfif session.isMobile>6<cfelse>5</cfif>%"
			}, {
				field: "Resolved",
				title: "Resolved",
				filterable: true,
				width: "<cfif session.isMobile>6<cfelse>8</cfif>%"
			}, {
				field: "IsBot",
				title: "Bot?",
				filterable: true,
				width: "<cfif session.isMobile>6<cfelse>7</cfif>%",
				template: "#= IsBot ? (window.galaxieT ? galaxieT('js.buttonYes') : 'Yes') : (window.galaxieT ? galaxieT('js.buttonNo') : 'No') #"</cfif>
			}, {
				field: "Date",
				title: "Date",
				filterable: true,
				width: "<cfif session.isMobile>30<cfelse>15</cfif>%",
				template: "#= dayjs(Date).format('MM/DD/YYYY h:mm A') #"
			}, {
				command: [$.extend(galaxieGridDeleteCommand("error", ["ErrorMessage"]), { attr: 'title="Delete this error from the log"' })],
				hidden: <cfoutput>#canDeleteErrors eq "true" ? "false" : "true"#</cfoutput>,
				title: "&nbsp;",
				width: "<cfif session.isMobile>20<cfelse>8</cfif>%"
			}]
		});

	});//document ready
</script>

</body>
</html>
