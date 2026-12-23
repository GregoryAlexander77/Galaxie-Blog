<!doctype html>
<cfsilent>
<!--- Kendo Grid version of ../jsGrid/visitorLog.cfm -- read only visitor log, optionally filtered
	by anonymousUserId (URL.optArgs), ipAddressId (URL.otherArgs), and/or postId (URL.otherArgs1),
	same as createAdminInterfaceWindow(48, anonymousUserId, ipAddressId, postId). Pass 0 for any
	argument you don't want to filter on. --->
<cfscript>
	gridName = "visitorLogGrid";
	// A virtual grid (2026-10-23, owner): rows are fetched a page at a time as you scroll, sorted and filtered on the server
	// (ProxyController.cfc getVisitorLogForVirtualGrid, blog.cfc getVisitorLogPage).
	getUrl = application.baseUrl & '/api/Visitors.cfc?method=getVisitorLogForVirtualGrid';
	param name="pageTitle" default="" type="string";
	if (structKeyExists(URL, "optArgs") and isNumeric(URL.optArgs) and URL.optArgs gt 0) {
		getUrl = getUrl & '&anonymousUserId=' & URL.optArgs;
		pageTitle = "Visitor Statistics by User " & URL.optArgs;
	}
	if (structKeyExists(URL, "otherArgs") and isNumeric(URL.otherArgs) and URL.otherArgs gt 0) {
		getUrl = getUrl & '&ipAddressId=' & URL.otherArgs;
		pageTitle = "Visitor Statistics By IP";
	}
	if (structKeyExists(URL, "otherArgs1") and isNumeric(URL.otherArgs1) and URL.otherArgs1 gt 0) {
		getUrl = getUrl & '&postId=' & URL.otherArgs1;
		pageTitle = "Visitor Statistics By Page";
	}
	// From the admin home's Visitors card (2026-10-20): createAdminInterfaceWindow(48, 'people') shows people only (no bots) from the
	// last 7 days, as the card counts them.
	if (structKeyExists(URL, "optArgs") and URL.optArgs eq "people") {
		getUrl = getUrl & '&peopleOnly=1&sinceDays=7';
		pageTitle = "Visitors this week (bots left out)";
	}
	// From the admin home's Reading now card (11-07, owner): createAdminInterfaceWindow(48, 'now') shows the people in the last 15
	// minutes, bots left out, as the card counts them.
	if (structKeyExists(URL, "optArgs") and URL.optArgs eq "now") {
		getUrl = getUrl & '&peopleOnly=1&sinceMinutes=15';
		pageTitle = "Reading now: people in the last 15 minutes (bots left out)";
	}
	// From the Traffic Sources window (2026-10-25): createAdminInterfaceWindow(48, 'from:google.com:30') shows the visits people
	// made from one site in the last 30 days (0 is everything in the log), bots left out, as Traffic Sources counts them.
	if (structKeyExists(URL, "optArgs") and reFind("^from:[a-z0-9][a-z0-9.-]*:(7|30|90|0)$", URL.optArgs)) {
		getUrl = getUrl & '&peopleOnly=1&referrerHost=' & listGetAt(URL.optArgs, 2, ":") & (listLast(URL.optArgs, ":") gt 0 ? '&sinceDays=' & listLast(URL.optArgs, ":") : '');
		pageTitle = "Visits from " & listGetAt(URL.optArgs, 2, ":") & (listLast(URL.optArgs, ":") gt 0 ? ", the last " & listLast(URL.optArgs, ":") & " days" : "") & " (bots left out)";
	}
	// From Traffic Sources' Countries (2026-12-16, Visitor locations): createAdminInterfaceWindow(48, 'country:DE:30') shows the visits
	// people from one country made in the last 30 days (0 is everything in the log), bots left out.
	if (structKeyExists(URL, "optArgs") and reFind("^country:[A-Z]{2}:(7|30|90|0)$", URL.optArgs)) {
		getUrl = getUrl & '&peopleOnly=1&countryCode=' & listGetAt(URL.optArgs, 2, ":") & (listLast(URL.optArgs, ":") gt 0 ? '&sinceDays=' & listLast(URL.optArgs, ":") : '');
		pageTitle = "Visits from people in " & listGetAt(URL.optArgs, 2, ":") & (listLast(URL.optArgs, ":") gt 0 ? ", the last " & listLast(URL.optArgs, ":") & " days" : "") & " (bots left out)";
	}
	// Country and City columns while a plugin provides locations (2026-12-16, Visitor locations), with the credit its data needs.
	showGeo = application.blog.plugins.hasGeo() and not session.isMobile;
	geoCredit = application.blog.plugins.geoCredit();
	getUrl = getUrl & '&csrfToken=' & csrfToken;
</cfscript>
</cfsilent>
<html>
<head><cfoutput>
	<script type="text/javascript" src="#application.baseUrl#/assets/libs/dayjs/dayjs.min.js"></script>
	</cfoutput>
	<cfif len(pageTitle)><h2><cfoutput>#pageTitle#</cfoutput></h2></cfif>
	<p>Every visit to your site while visitor logging is on, newest first: the post they read, where they came from, whether it looked like a bot, and who they were signed in as. Visits are kept for as long as Blog Options &gt; Logging says. More rows load as you scroll. All columns can be sorted and filtered.</p>
</head>

<body>

<cfset exportUrl = replace(getUrl, 'method=getVisitorLogForVirtualGrid', 'method=exportVisitorLog')>
<cfinclude template="../exportButton.cfm">
<div id="<cfoutput>#gridName#</cfoutput>"></div>
<cfif showGeo and not structIsEmpty(geoCredit)><p class="k-form-hint" style="margin-top: 6px"><cfoutput><a href="#encodeForHtmlAttribute(geoCredit.url)#" target="_blank" rel="noopener">#encodeForHtml(geoCredit.text)#</a></cfoutput></p></cfif>

<script type="text/x-kendo-template" id="anonymousUserIdTemplate">
	<a href="javascript:createAdminInterfaceWindow(63, #: AnonymousUserId #);">#: AnonymousUserId #</a>
</script>
<script type="text/x-kendo-template" id="ipAddressTemplate">
	<a href="javascript:createAdminInterfaceWindow(64,0,#: IpAddressId #,0);" style="overflow-wrap: anywhere">#: IpAddress #</a>
</script>
<cfif not session.isMobile>
<script type="text/x-kendo-template" id="postTitleTemplate">
	# if (data.VisitingHomePage) { # Home # } else if (data.PostTitle) { # <a href="javascript:createAdminInterfaceWindow(48,0,0,#: PostId #);">#: PostTitle #</a> # } #
</script>
</cfif>

<script>
	<!--- Signed-in members (2026-10-17, owner): their round picture (or initials) and name instead of only a browser; it opens
	their page in Members. Admins keep their name. MemberName, MemberEmail and MemberPicture come from getVisitorLogForGrid. --->
	<!--- Where a visitor came from (2026-10-25, owner): the referring site's name (google.com), the full address when pointed at,
	empty for a direct visit. Text only: the address comes from outside the blog. --->
	function visitorReferrer(item) {
		var full = String(item.HttpReferrer || "");
		if (!full) { return ""; }
		var host = full.replace(/^[a-z]+:\/\//i, "").replace(/^www\./i, "").split(/[\/?#:]/)[0];
		var esc = function (v) { return $("<div/>").text(v).html(); };
		return '<span title="' + esc(full) + '">' + esc(host || full) + '</span>';
	}
	function visitorSignedInAs(item) {
		var text = function(value) { return $("<div/>").text(value === null || value === undefined ? "" : String(value)).html(); };
		if (item.MemberName) {
			var words = String(item.MemberName).split(/\s+/).filter(function(word) { return word.length; });
			var initials = words.length > 1 ? words[0].charAt(0) + words[words.length - 1].charAt(0) : String(item.MemberName).charAt(0);
			var circle = item.MemberPicture
				? '<img src="' + text(item.MemberPicture) + '" alt="" style="width: 24px; height: 24px; border-radius: 50%; object-fit: cover; vertical-align: middle;">'
				: '<span class="k-state-selected" style="display: inline-flex; align-items: center; justify-content: center; width: 24px; height: 24px; border-radius: 50%; font-size: 10px; font-weight: bold; vertical-align: middle;">' + text(initials.toUpperCase()) + '</span>';
			return '<a href="javascript:void(0);" class="visitorMemberLink" data-email="' + text(item.MemberEmail) + '">' + circle + ' ' + text(item.MemberName) + '</a>';
		}
		return text(item.FullName);
	}
	$(document).off("click.visitorMember").on("click.visitorMember", ".visitorMemberLink", function(event) {
		event.preventDefault();
		createAdminInterfaceWindow(98, encodeURIComponent($(this).attr("data-email")));
	});

	$(document).ready(function() {

		visitorLogDs = new kendo.data.DataSource({
			// Server paging, sorting and filtering: the grid posts { take, skip, sort, filter } as JSON.
			serverPaging: true,
			serverSorting: true,
			serverFiltering: true,
			pageSize: 100,
			transport: {
				read: {
					url: "<cfoutput>#getUrl#</cfoutput>",
					dataType: "json",
					// ColdFusion needs this content type for a JSON request body.
					contentType: "application/json; charset=utf-8",
					type: "POST"
				},
				parameterMap: function (options) {
					// Dates go as the visitor's own time (yyyy-MM-dd HH:mm:ss), not UTC, so "is equal to" a day means that day.
					(function localDates(filter) {
						if (!filter || !filter.filters) { return; }
						$.each(filter.filters, function (i, f) {
							if (f.filters) { localDates(f); } else if (f.value instanceof Date) { f.value = kendo.toString(f.value, "yyyy-MM-dd HH:mm:ss"); }
						});
					})(options.filter);
					return JSON.stringify(options);
				}
			},
			cache: false,
			schema: {
				data: "data",
				total: "total",
				model: {
					id: "uid",
					fields: {
						AnonymousUserId: { type: "number", editable: false, nullable: true },
						IpAddress: { type: "string", editable: false, nullable: true },
						IpAddressId: { type: "number", editable: false, nullable: true },
						Country: { type: "string", editable: false, nullable: true },
						City: { type: "string", editable: false, nullable: true },
						FullName: { type: "string", editable: false, nullable: true },
						PostTitle: { type: "string", editable: false, nullable: true },
						PostId: { type: "number", editable: false, nullable: true },
						VisitingHomePage: { type: "boolean", editable: false, nullable: true },
						IsBot: { type: "boolean", editable: false, nullable: true },
						HttpReferrer: { type: "string", editable: false, nullable: true },
						Date: { type: "date", editable: false, nullable: false }
					}
				}
			}
		});

		$("#<cfoutput>#gridName#</cfoutput>").kendoGrid({
			dataSource: visitorLogDs,
			<cfif session.isMobile>mobile: true,</cfif>
			height: 725,
			navigatable: true,
			filterable: true,
			sortable: { mode: "multiple", allowUnsort: true, showIndexes: true },
			// Virtual scrolling: rows load as you scroll (no page numbers). Grouping is off - it would only group the rows loaded so far.
			scrollable: { virtual: true },
			pageable: { numeric: false, previousNext: false, refresh: true },
			groupable: false,
			selectable: "<cfif session.isMobile>cell<cfelse>multiple cell</cfif>",
			allowCopy: true,
			reorderable: true,
			resizable: true,
			columnMenu: true,
			columns: [{
				field: "AnonymousUserId",
				title: "UserId",
				filterable: true,
				width: "<cfif session.isMobile>15<cfelse>7</cfif>%",
				template: kendo.template($("#anonymousUserIdTemplate").html())
			}, {
				field: "IpAddress",
				title: "IP Address",
				filterable: true,
				width: "<cfif session.isMobile>25<cfelse>12</cfif>%",
				template: kendo.template($("#ipAddressTemplate").html())
			<cfif showGeo>}, {
				field: "City",
				title: "City",
				filterable: true,
				width: "7%",
				template: function(item) { return $("<div/>").text([item.City, item.Region].filter(function (v) { return v; }).join(", ")).attr("title", "").html(); }
			}, {
				field: "Country",
				title: "Country",
				filterable: true,
				width: "7%",
				template: function(item) { return $("<div/>").text(item.Country || "").html(); }
			</cfif>}, {
				field: "FullName",
				title: "Signed in as",
				filterable: true,
				width: "<cfif session.isMobile>30<cfelse>15</cfif>%",
				template: function(item) { return visitorSignedInAs(item); }
			<cfif not session.isMobile>}, {
				field: "PostTitle",
				title: "Post",
				filterable: true,
				width: "<cfif showGeo>20<cfelse>28</cfif>%",
				template: kendo.template($("#postTitleTemplate").html())
			}, {
				field: "HttpReferrer",
				title: "Came from",
				filterable: true,
				width: "<cfif showGeo>14<cfelse>20</cfif>%",
				template: function(item) { return visitorReferrer(item); }</cfif>
			}, {
				field: "IsBot",
				title: "Bot?",
				filterable: true,
				width: "<cfif session.isMobile>10<cfelse>5</cfif>%",
				template: "#= IsBot ? (window.galaxieT ? galaxieT('js.buttonYes') : 'Yes') : (window.galaxieT ? galaxieT('js.buttonNo') : 'No') #"
			}, {
				field: "Date",
				title: "Date",
				filterable: true,
				width: "<cfif session.isMobile>30<cfelse>13</cfif>%",
				<!--- A short date (2026-10-25), to make room for Came from. --->
				template: "#= dayjs(Date).format('MM/DD/YY h:mm A') #"
			}]
		});

	});//document ready
</script>

</body>
</html>
