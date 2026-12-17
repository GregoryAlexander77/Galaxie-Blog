<!doctype html>
<cfsilent>
<cfscript>
	gridName = "visitorLogGrid";
	showEditButton = false;
	// Note: this grid has various arguments, the usage is return createAdminInterfaceWindow(63, anonymousUserId,IpAddressId,postId) send in by the URL. The vars are: createCustomInterfaceWindow(Id, optArgs, otherArgs, otherArgs1) You can send in a 0 for one of the arguments if you don't want to filter by one of the criteria. We will construct the URL sent to the server dyncamically
	// 2026-10-24 (owner): one page at a time from the server (getVisitorLogForJsGrid), not up to 5000 rows at once. The window's own
	// limits go as fixed* names, since the grid's filters send the plain column names.
	getUrl = application.baseUrl & '/api/Visitors.cfc?method=getVisitorLogForJsGrid';
	param name="pageTitle" default="" type="string";
	// Construct the URL
	if (structKeyExists(URL, "optArgs") and isNumeric(URL.optArgs) and URL.optArgs gt 0) {
		getUrl = getUrl & '&fixedAnonymousUserId=' & URL.optArgs;
		pageTitle = "Visitor Statistics by User" & URL.optArgs;
	}
	// Append the IpAddressId
	if (structKeyExists(URL, "otherArgs") and isNumeric(URL.otherArgs) and URL.otherArgs gt 0) {
		getUrl = getUrl & '&fixedIpAddressId=' & URL.otherArgs;
		pageTitle = "Visitor Statistics By IP";
	}
	// Append the postId
	if (structKeyExists(URL, "otherArgs1") and isNumeric(URL.otherArgs1) and URL.otherArgs1 gt 0) {
		getUrl = getUrl & '&fixedPostId=' & URL.otherArgs1;
		pageTitle = "Visitor Statistics By Page";
	}
	// Finally, attach the csrfToken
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
	// From Traffic Sources' Countries (2026-12-16, Visitor locations): createAdminInterfaceWindow(48, 'country:DE:30').
	if (structKeyExists(URL, "optArgs") and reFind("^country:[A-Z]{2}:(7|30|90|0)$", URL.optArgs)) {
		getUrl = getUrl & '&peopleOnly=1&countryCode=' & listGetAt(URL.optArgs, 2, ":") & (listLast(URL.optArgs, ":") gt 0 ? '&sinceDays=' & listLast(URL.optArgs, ":") : '');
		pageTitle = "Visits from people in " & listGetAt(URL.optArgs, 2, ":") & (listLast(URL.optArgs, ":") gt 0 ? ", the last " & listLast(URL.optArgs, ":") & " days" : "") & " (bots left out)";
	}
	// A Country column while a plugin provides locations (2026-12-16, Visitor locations).
	showGeo = application.blog.plugins.hasGeo() and not session.isMobile;
	geoCredit = application.blog.plugins.geoCredit();
	getUrl = getUrl & '&csrfToken=' & csrfToken;
</cfscript>

<!------>
<cfdump var="#URL#" label="url">
<cfoutput>
	URL.optArgs: #URL.optArgs#<br/>
	URL.otherArgs: #URL.otherArgs# <br/>
	URL.otherArgs1: #URL.otherArgs1#<br/>
	getUrl: #getUrl#<br/>
</cfoutput>

</cfsilent>
<html>
<head><cfoutput>
	<link type="text/css" rel="stylesheet" href="<cfoutput>#application.baseUrl#</cfoutput>/assets/libs/jsGrid/jsgrid.min.css" />
	<!---<link type="text/css" rel="stylesheet" href="/test/kendoThemeCss.css" />--->
	<cfinclude template="#application.baseUrl#/assets/libs/jsGrid/kendoThemeCss.cfm">
	<script type="text/javascript" src="#application.baseUrl#/assets/libs/jsGrid/jsgrid.min.js"></script>
	<script type="text/javascript" src="#application.baseUrl#/assets/libs/dayjs/dayjs.min.js"></script>
	</cfoutput><!--- Font Awesome: the admin page already loads 6.7.2 (head.cfm), and 6 still answers to the 4.x name "FontAwesome" used by the buttons below, so the old 4.7 link from stackpath.bootstrapcdn.com is gone (2026-11-11). --->
	
	<cfif len(pageTitle)><h2><cfoutput>#pageTitle#</cfoutput></h2></cfif>
	<p>Every visit to your site while visitor logging is on, newest first: the post they read, where they came from, whether it looked like a bot, and who they were signed in as. Visits are kept for as long as Blog Options &gt; Logging says. Each page loads from the server as you move through the pages, so the whole log is here. To search, type above a column and press the search button on the right.</p>
	
	<style>
		body {
			font: 15px Arial, sans-serif;
		}
	
		<!--- FontAwesome HEX codes: Edit f044 or f6d9 Round edit F05D Check f00c Delete f1f8 Search f002 Eraser f12d Cancel f05e Add f067 Filter f0b0 Notes: make sure to remove the .jsgrid .jsgrid-button { background-image: url in the css file in the jsgrid .jsgrid-button declarations (there are two locations in the .css file), otherwise, a big red x will be overlaid on the controls. --->

		.jsgrid-button {
			position: relative;
			display: inline-block;
			font-family: "FontAwesome" !important;
			font-size: 16px;
			line-height: 16px;
			font-style: normal;
			font-weight: 400;
			cursor: pointer;
			background: 0 0;
			border: none;
			width: 14px;
			height: 14px;
			padding: 0;
			opacity: .5
		}
		.jsgrid .jsgrid-button + .jsgrid-button {
			margin-left: 5px
		}
		.jsgrid .jsgrid-insert-mode-button {
			color: #FFF;
			opacity: 1
		}
		.jsgrid-edit-button:before {
			content: '\f044' !important;/* Fontawesome edit button */
		}
		.jsgrid .jsgrid-update-button:before {
			content: '\f00c' !important;/* Fontawesome check button */
		}
		.jsgrid .jsgrid-cancel-edit-button:before {
			content: '\f05e' !important;/* Fontawesome cancel button */
		}
		.jsgrid .jsgrid-search-button:before {
			content: '\f002' !important;/* Fontawesome search button */
		}
		.jsgrid .jsgrid-clear-filter-button:before {
			content: '\f0b0' !important;/* Fontawesome filter button */
		}
		.jsgrid .jsgrid-delete-button:before {
			content: '\f1f8' !important;/* Fontawesome delete button */
		}
	</style>
</head>

<body>
	
<!--- Container for the grid --->
<cfset exportUrl = replace(getUrl, 'method=getVisitorLogForJsGrid', 'method=exportVisitorLog')>
<cfinclude template="../exportButton.cfm">
<div id="<cfoutput>#gridName#</cfoutput>"></div>
<cfif showGeo and not structIsEmpty(geoCredit)><p class="k-form-hint" style="margin-top: 6px"><cfoutput><a href="#encodeForHtmlAttribute(geoCredit.url)#" target="_blank" rel="noopener">#encodeForHtml(geoCredit.text)#</a></cfoutput></p></cfif>

	<script>
	<!--- Get the page width. This is necessary to use percentage based widths in the columns. --->
	var pageWidth = $("#<cfoutput>#gridName#</cfoutput>").parent().width() - 100;

	<!--- Rebind our custom buttons. --->
	window.FontAwesomeConfig = {
		autoReplaceSvg: 'nest' 
	}

	<!--- Set up the grid. --->
	<!--- Signed-in members (2026-10-17, owner): their round picture (or initials) and name instead of only a browser; it opens
	their page in Members. Admins keep their name. MemberName, MemberEmail and MemberPicture come from getVisitorLogForJsGrid. --->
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

	$(function() {
			
		jsGrid.setDefaults({
			tableClass: "jsgrid-table table table-striped table-hover"
		});

		jsGrid.setDefaults("control", {
			_createGridButton: function (cls, tooltip, clickHandler) {
				var grid = this._grid;
				return $("<button>").addClass(this.buttonClass).addClass(cls).attr({
					type: "button",
					title: tooltip
				}).on("click", function (e) {
					clickHandler(grid, e)
				})
			}
		});

		jsGrid.setDefaults("select", {
			_createSelect: function () {
				var $result = $("<select>").attr("class", "form-control"),
					valueField = this.valueField,
					textField = this.textField,
					selectedIndex = this.selectedIndex;
				$.each(this.items, function (index, item) {
					var value = valueField ? item[valueField] : index,
					text = textField ? item[textField] : item;
					var $option = $("<option>").attr("value", value).text(text).appendTo($result);
					$option.prop("selected", (selectedIndex === index));
				});
				return $result;
			}
		});
		  
		<!--- Grid declaration --->
		$("#<cfoutput>#gridName#</cfoutput>").jsGrid({
			height: "720px",
			width: "100%",
			filtering: true,
			editing: false,
			sorting: true,
			paging: true,
			<!--- The server pages, sorts and filters; jsGrid sends pageIndex, pageSize, sortField and sortOrder with the filters. --->
			pageLoading: true,
			autoload: true,
			pageSize: 15,
			pageButtonCount: 5,
			controller: {
				loadData: function (filter) {
					return $.ajax({
						type: "GET",
						url: "<cfoutput>#getUrl#</cfoutput>", 
						data: filter,
						dataType: "json"
					<!--- Note: you can't simply use the xhr done, complete or success methods here. If you do, the 'please wait' dialog will stay up indefinately as jsGrid does not think that the ajax is done. Instead, we must use a promise, ie the 'then' statement like we are doing here. --->
					}).then(function(result) {
						<!--- With pageLoading, jsGrid wants the page and the number of rows in all: { data, itemsCount }. --->
						return { data: result.data, itemsCount: result.itemsCount };
					<!--- Extract any errors. This is a new jQuery promise based function as of jQuery 1.8. --->
					}).fail(function (jqXHR, textStatus, error) {
						<!--- This is a secured function. Display the login screen if there is a 403 response header. --->
						if (jqXHR.status === 403) { 
							createLoginWindow(); 
						} else {//...if (jqXHR.status === 403) { 
							<!--- The full response is: jqXHR.responseText, but we just want to extract the error. --->
							$.when(kendo.ui.ExtAlertDialog.show({ title: "Error while consuming the getUserHistoryForGrid function", message: error, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }) // or k-ext-error, k-ext-information, k-ext-question, k-ext-warning.  You can also specify height.
								).done(function () {
								<!--- Do nothing --->
							});
						}//...if (jqXHR.status === 403) { 
					});
				},
			},
			<!--- Fields --->
			fields: [
				{ 
					name: "AnonymousUserId", 
					type: "text",
					title: "UserId",
					editing: false,
					width: (pageWidth*(<cfif session.isMobile>10<cfelse>7</cfif>/100)),
					itemTemplate: function(value, item) {
						<!--- Link to the visitor details --->
						return '<a href="javascript:createAdminInterfaceWindow(63, ' + item.AnonymousUserId + ');">' + value + '</a>';
					}
				},
				{ 
					name: "IpAddress", 
					type: "text",
					title: "IP Address",
					editing: false,
					width: (pageWidth*(<cfif session.isMobile>25<cfelse>12</cfif>/100)),
					itemTemplate: function(value, item) {
						<!--- Link to this page using the ipAddressId (createAdminInterfaceWindow(48,[anonymousUserId,ipAddressId,postId]). This will show all of the pages that the ip has visited, not necessarilly the anonymous user which is a unique combination of the user agent and ip. --->
					  	return '<a href="javascript:createAdminInterfaceWindow(64,0,' + item.IpAddressId + ',0);" style="overflow-wrap: anywhere">' + value + '</a>';
					}
				},
				<cfif showGeo>
				{
					name: "City",
					type: "text",
					title: "City",
					editing: false,
					width: (pageWidth*(10/100)),
					itemTemplate: function(value, item) { return $("<div/>").text([value, item.Region].filter(function (v) { return v; }).join(", ")).html(); }
				},
				{
					name: "Country",
					type: "text",
					title: "Country",
					editing: false,
					width: (pageWidth*(8/100)),
					itemTemplate: function(value, item) { return $("<div/>").text(value || "").html(); }
				},
				</cfif>
				{ 
					name: "FullName", 
					type: "text",
					title: "Signed in as",
					editing: false,
					width: (pageWidth*(<cfif session.isMobile>30<cfelse>15</cfif>/100)),
					itemTemplate: function(value, item) { return visitorSignedInAs(item); },
				},
				<!--- We just don't have the room for the posts on mobile. --->
				<cfif not session.isMobile>
				{ 
					name: "PostTitle", 
					type: "text",
					title: "Post",
					editing: false,
					width: (pageWidth*(<cfif showGeo>20<cfelse>28</cfif>/100)),
					itemTemplate: function(value, item) {
						<!--- Don't show null posts --->
						if (item.VisitingHomePage) {
							return 'Home';
						} else if (item.PostTitle !== null) {
							<!--- Link to this page using the anonymousUserId and postId (createAdminInterfaceWindow(48,[anonymousUserId,ipAddressId,postId]). This will show all of the visitors for a given page --->
					  		return '<a href="javascript:createAdminInterfaceWindow(48, 0,0,' + item.PostId + ');">' + value + '</a>';
						}
					}
				},
				{
					name: "httpReferrer",
					type: "text",
					title: "Came from",
					editing: false,
					width: (pageWidth*(20/100)),
					itemTemplate: function(value, item) { return visitorReferrer(item); }
				},
				</cfif>
				{ 
					name: "IsBot", 
					type: "checkbox",
					title: "Bot?",
					editing: false,
					width: (pageWidth*(<cfif session.isMobile>10<cfelse>5</cfif>/100))
				},
				{ 	
					name: "dateVisited", 
					type: "date",
					title: "Date",
					editing: false,
					width: (pageWidth*(<cfif session.isMobile>30<cfelse>13</cfif>/100)),
					itemTemplate: function (value, item) {
						<!--- Format the date using the dayjs lib. --->
						return dayjs(item.Date).format('MM/DD/YY h:mm A');
					}
				}

				]
			});
		});

   	</script>
	
	<script>
		<!--- Script to add custom font awesome buttons. This does not need to be editted unless you want to change the css class names (ie jsgrid-button etc). --->
		(function(jsGrid, $, undefined) {

			var Field = jsGrid.Field;

			function ControlField(config) {
				Field.call(this, config);
				this.includeInDataExport = false;
				this._configInitialized = false;
			}

			ControlField.prototype = new Field({
				css: "jsgrid-control-field",
				align: "center",
				width: 50,
				filtering: false,
				inserting: false,
				editing: false,
				sorting: false,

				buttonClass: "jsgrid-button",
				modeButtonClass: "jsgrid-mode-button",

				modeOnButtonClass: "jsgrid-mode-on-button",
				searchModeButtonClass: "jsgrid-search-mode-button",
				insertModeButtonClass: "jsgrid-insert-mode-button",
				editButtonClass: "jsgrid-edit-button",
				deleteButtonClass: "jsgrid-delete-button",
				searchButtonClass: "jsgrid-search-button",
				clearFilterButtonClass: "jsgrid-clear-filter-button",
				insertButtonClass: "jsgrid-insert-button",
				updateButtonClass: "jsgrid-update-button",
				cancelEditButtonClass: "jsgrid-cancel-edit-button",

				searchModeButtonTooltip: "Show the search row",
				insertModeButtonTooltip: "Show the row for adding a new visit",
				editButtonTooltip: "Change this row here in the grid",
				deleteButtonTooltip: "Delete this visit from the log",
				searchButtonTooltip: "Search for what you typed in the search row",
				clearFilterButtonTooltip: "Clear the search and show everything",
				insertButtonTooltip: "Add this new visit",
				updateButtonTooltip: "Save the changes to this row",
				cancelEditButtonTooltip: "Throw away the changes to this row",

				editButton: <cfoutput>#showEditButton#</cfoutput>,
				deleteButton: false,
				clearFilterButton: true,
				modeSwitchButton: true,

				_initConfig: function() {
					this._hasFiltering = this._grid.filtering;
					this._hasInserting = this._grid.inserting;

					if(this._hasInserting && this.modeSwitchButton) {
						this._grid.inserting = false;
					}

					this._configInitialized = true;
				},

				headerTemplate: function() {
					if(!this._configInitialized) {
						this._initConfig();
					}

					var hasFiltering = this._hasFiltering;
					var hasInserting = this._hasInserting;

					if(!this.modeSwitchButton || (!hasFiltering && !hasInserting))
						return "";

					if(hasFiltering && !hasInserting)
						return this._createFilterSwitchButton();

					if(hasInserting && !hasFiltering)
						return this._createInsertSwitchButton();

					return this._createModeSwitchButton();
				},

				itemTemplate: function(value, item) {
					var $result = $([]);

					if(this.editButton) {
						$result = $result.add(this._createEditButton(item));
					}

					if(this.deleteButton) {
						$result = $result.add(this._createDeleteButton(item));
					}

					return $result;
				},

				filterTemplate: function() {
					var $result = this._createSearchButton();
					return this.clearFilterButton ? $result.add(this._createClearFilterButton()) : $result;
				},

				insertTemplate: function() {
					return this._createInsertButton();
				},

				editTemplate: function() {
					return this._createUpdateButton().add(this._createCancelEditButton());
				},

				_createFilterSwitchButton: function() {
					return this._createOnOffSwitchButton("filtering", this.searchModeButtonClass, true);
				},

				_createInsertSwitchButton: function() {
					return this._createOnOffSwitchButton("inserting", this.insertModeButtonClass, false);
				},

				_createOnOffSwitchButton: function(option, cssClass, isOnInitially) {
					var isOn = isOnInitially;

					var updateButtonState = $.proxy(function() {
						$button.toggleClass(this.modeOnButtonClass, isOn);
					}, this);

					var $button = this._createGridButton(this.modeButtonClass + " " + cssClass, "", function(grid) {
						isOn = !isOn;
						grid.option(option, isOn);
						updateButtonState();
					});

					updateButtonState();

					return $button;
				},

				_createModeSwitchButton: function() {
					var isInserting = false;

					var updateButtonState = $.proxy(function() {
						$button.attr("title", isInserting ? this.searchModeButtonTooltip : this.insertModeButtonTooltip)
							.toggleClass(this.insertModeButtonClass, !isInserting)
							.toggleClass(this.searchModeButtonClass, isInserting);
					}, this);

					var $button = this._createGridButton(this.modeButtonClass, "", function(grid) {
						isInserting = !isInserting;
						grid.option("inserting", isInserting);
						grid.option("filtering", !isInserting);
						updateButtonState();
					});

					updateButtonState();

					return $button;
				},

				_createEditButton: function(item) {
					return this._createGridButton(this.editButtonClass, this.editButtonTooltip, function(grid, e) {
						grid.editItem(item);
						e.stopPropagation();
					});
				},

				_createDeleteButton: function(item) {
					return this._createGridButton(this.deleteButtonClass, this.deleteButtonTooltip, function(grid, e) {
						grid.deleteItem(item);
						e.stopPropagation();
					});
				},

				_createSearchButton: function() {
					return this._createGridButton(this.searchButtonClass, this.searchButtonTooltip, function(grid) {
						grid.search();
					});
				},

				_createClearFilterButton: function() {
					return this._createGridButton(this.clearFilterButtonClass, this.clearFilterButtonTooltip, function(grid) {
						grid.clearFilter();
					});
				},

				_createInsertButton: function() {
					return this._createGridButton(this.insertButtonClass, this.insertButtonTooltip, function(grid) {
						grid.insertItem().done(function() {
							grid.clearInsert();
						});
					});
				},

				_createUpdateButton: function() {
					return this._createGridButton(this.updateButtonClass, this.updateButtonTooltip, function(grid, e) {
						grid.updateItem();
						e.stopPropagation();
					});
				},

				_createCancelEditButton: function() {
					return this._createGridButton(this.cancelEditButtonClass, this.cancelEditButtonTooltip, function(grid, e) {
						grid.cancelEdit();
						e.stopPropagation();
					});
				},

				_createGridButton: function(cls, tooltip, clickHandler) {
					var grid = this._grid;

					return $("<input>").addClass(this.buttonClass)
						.addClass(cls)
						.attr({
							type: "button",
							title: tooltip
						})
						.on("click", function(e) {
							clickHandler(grid, e);
						});
				},

				editValue: function() {
					return "";
				}

			});

			jsGrid.fields.control = jsGrid.ControlField = ControlField;

		}(jsGrid, jQuery));
	</script>

</body>

</html>