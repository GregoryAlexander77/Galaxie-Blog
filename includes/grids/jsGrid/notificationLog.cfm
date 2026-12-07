<!doctype html>
<cfsilent>
<!--- The Notification Log (window 128, 2026-11-16, owner: useful when debugging): every notification sent in the last 90 days -
when, to whom, what kind, the words they saw, who caused it and from which page. Read-only; the grid filters and sorts in the
browser (ProxyController getNotificationLogForGrid, NotificationLog.cfc). Made from ./emailLog.cfm. --->
<cfset gridName = "notificationLogGrid">
<cfset showEditButton = false>
<cfset showDeleteButton = false>
<cfparam name="pageTitle" default="" type="string">
<cfset getUrl = application.baseUrl & '/common/cfc/ProxyController.cfc?method=getNotificationLogForGrid&gridType=jsGrid&csrfToken=' & csrfToken>
<cfset exportUrl = application.baseUrl & '/common/cfc/ProxyController.cfc?method=exportNotificationLog&csrfToken=' & csrfToken>
</cfsilent>
<html>
<head><cfoutput>
	<link type="text/css" rel="stylesheet" href="<cfoutput>#application.baseUrl#</cfoutput>/common/libs/jsGrid/jsgrid.min.css" />
	<!---<link type="text/css" rel="stylesheet" href="/test/kendoThemeCss.css" />--->
	<cfinclude template="#application.baseUrl#/common/libs/jsGrid/kendoThemeCss.cfm">
	<script type="text/javascript" src="#application.baseUrl#/common/libs/jsGrid/jsgrid.min.js"></script>
	<script type="text/javascript" src="#application.baseUrl#/common/libs/dayjs/dayjs.min.js"></script>
	</cfoutput><!--- Font Awesome: the admin page already loads 6.7.2 (head.cfm), and 6 still answers to the 4.x name "FontAwesome" used by the buttons below, so the old 4.7 link from stackpath.bootstrapcdn.com is gone (2026-11-11). --->
	
	<cfif len(pageTitle)><h2><cfoutput>#pageTitle#</cfoutput></h2></cfif>
	<p>Every notification the blog sent in the last 90 days, newest first: who it was for, the words they saw, and who caused it. A notification only shows on pages that are open at the time, so "Sent to open pages" means it went out, not that someone saw it. Hover over a status to see the page that caused it. To search, type above a column and press the search button on the right.</p>
	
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
<cfinclude template="../exportButton.cfm">
<div id="<cfoutput>#gridName#</cfoutput>"></div>

	<script>
	<!--- Get the page width. This is necessary to use percentage based widths in the columns. --->
	var pageWidth = $("#<cfoutput>#gridName#</cfoutput>").parent().width() - 100;

	<!--- Rebind our custom buttons. --->
	window.FontAwesomeConfig = {
		autoReplaceSvg: 'nest' 
	}

	<!--- Names and addresses come from visitors: every cell is text, never HTML. --->
	function plainText(value) { return $("<span>").text(value == null ? "" : value); }

	<!--- Set up the grid. --->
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
			autoload: true,
			pageSize: 15,
			pageButtonCount: 5,
			controller: {
				<!--- Loaded once, then filtered here: everything kept is at most 90 days. --->
				loadData: function (filter) {
					var load = window.notificationLogRows ? $.Deferred().resolve(window.notificationLogRows) : $.ajax({
						type: "GET",
						url: "<cfoutput>#getUrl#</cfoutput>",
						dataType: "json"
					}).then(function (result) {
						if (typeof result === "string") { try { result = JSON.parse(result); } catch (e) { result = { data: [] }; } }
						window.notificationLogRows = (result && result.data) || [];
						return window.notificationLogRows;
					}).fail(function (jqXHR, textStatus, error) {
						if (jqXHR.status === 403) { createLoginWindow(); }
						else { $.when(kendo.ui.ExtAlertDialog.show({ title: "The Notification Log could not be read", message: error, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })); }
					});
					return load.then(function (rows) {
						return $.grep(rows, function (r) {
							return ["Sent", "Audience", "SentTo", "Kind", "Message", "Status"].every(function (f) {
								var want = $.trim(filter[f] || "").toLowerCase();
								<!--- The Notification column shows the title and the message: a search looks in both, and in who caused it. --->
								var have = f === "Message" ? (r.Title || "") + " " + (r.Message || "") + " " + (r.Cause || "") : String(r[f] || "");
								return !want || have.toLowerCase().indexOf(want) >= 0;
							});
						});
					});
				}
			},
			<!--- Fields --->
													 
			fields: [
				{ name: "Sent", type: "text", title: "Sent", width: (pageWidth*(<cfif session.isMobile>25<cfelse>12</cfif>/100)),
					itemTemplate: function (value) { return dayjs(value).format('MM/DD/YYYY h:mm A'); } },
				<cfif not session.isMobile>
				{ name: "Audience", type: "text", title: "For", width: (pageWidth*(7/100)), itemTemplate: plainText },
				</cfif>
				{ name: "SentTo", type: "text", title: "Sent to", width: (pageWidth*(<cfif session.isMobile>28<cfelse>16</cfif>/100)), itemTemplate: plainText },
				<cfif not session.isMobile>
				{ name: "Kind", type: "text", title: "Kind", width: (pageWidth*(10/100)), itemTemplate: plainText },
				</cfif>
				{ name: "Message", type: "text", title: "Notification", width: (pageWidth*(<cfif session.isMobile>37<cfelse>36</cfif>/100)),
					<!--- The title in bold, then the words; who caused it on hover. --->
					itemTemplate: function (value, item) {
						return $("<span>").attr("title", item.Cause ? "Caused by " + item.Cause : "")
							.append($("<b>").text(item.Title || "")).append(document.createTextNode(" " + (value || "")));
					} },
				<cfif not session.isMobile>
				{ name: "Status", type: "text", title: "Status", width: (pageWidth*(14/100)),
					<!--- One that couldn't be shown in amber; the page that caused it on hover. --->
					itemTemplate: function (value, item) {
						var cell = $("<span>").text(value).attr("title", item.Page ? "From " + item.Page : "");
						if (/^Not shown/.test(value || "")) { cell.css({ color: "#b45309", fontWeight: "bold" }); }
						return cell;
					} },
				</cfif>
				{ type: "control", width: (pageWidth*(<cfif session.isMobile>10<cfelse>5</cfif>/100)) }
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
				insertModeButtonTooltip: "Show the row for adding a new notification",
				editButtonTooltip: "Change this row here in the grid",
				deleteButtonTooltip: "Delete this notification from the log",
				searchButtonTooltip: "Search for what you typed in the search row",
				clearFilterButtonTooltip: "Clear the search and show everything",
				insertButtonTooltip: "Add this new notification",
				updateButtonTooltip: "Save the changes to this row",
				cancelEditButtonTooltip: "Throw away the changes to this row",

				editButton: <cfoutput>#showEditButton#</cfoutput>,
				deleteButton: <cfoutput>#showDeleteButton#</cfoutput>,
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