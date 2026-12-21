<!doctype html>
<cfsilent>
<cfscript>
	gridName = "commentGrid";
	showEditButton = true;
</cfscript>
</cfsilent>
<html>
<head><cfoutput>
	<link type="text/css" rel="stylesheet" href="<cfoutput>#application.baseUrl#</cfoutput>/assets/libs/jsGrid/jsgrid.min.css" />
	<!---<link type="text/css" rel="stylesheet" href="/test/kendoThemeCss.css" />--->
	<cfinclude template="#application.baseUrl#/assets/libs/jsGrid/kendoThemeCss.cfm">
	<script type="text/javascript" src="#application.baseUrl#/assets/libs/jsGrid/jsgrid.min.js"></script>
	<script type="text/javascript" src="#application.baseUrl#/assets/libs/dayjs/dayjs.min.js"></script>
	</cfoutput><!--- Font Awesome: the admin page already loads 6.7.2 (head.cfm), and 6 still answers to the 4.x name "FontAwesome" used by the buttons below, so the old 4.7 link from stackpath.bootstrapcdn.com is gone (2026-11-11). --->
	
	<p>All columns are sortable and most are searchable. To search, enter the search term on top of the column and click the search link at the right of the page. You can also approve a comment by clicking the edit icon, selecting the comment that you wish to approve, and click on the update checkmark on the right of the page. Additionally, you can view or edit the comment or post details by clicking on one of the links, change what a comment says with its Edit button (a typo, a code block or a link), answer a comment with its Reply button, or see it on its post with its Open button. Comments from people on your <a href="javascript:createAdminInterfaceWindow(125);">Trusted Commenters</a> list appear without waiting for approval.</p>
	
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
<cfset exportUrl = application.baseUrl & '/api/Comments.cfc?method=exportComments&csrfToken=' & csrfToken>
<cfinclude template="../exportButton.cfm">
<div id="<cfoutput>#gridName#</cfoutput>"></div>

	<script>
	<!--- Get the page width. This is necessary to use percentage based widths in the columns. --->
	var pageWidth = $("#<cfoutput>#gridName#</cfoutput>").parent().width() - 100;

	<!--- Rebind our custom buttons. --->
	window.FontAwesomeConfig = {
		autoReplaceSvg: 'nest' 
	}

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
			editing: true,
			sorting: true,
			paging: true,
			autoload: true,
			pageSize: 15,
			pageButtonCount: 5,
			deleteConfirm: "Do you really want to delete this comment?",
			controller: {
				loadData: function (filter) {
					console.log(filter);
					return $.ajax({
						type: "GET",
						url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Comments.cfc?method=getCommentsForGrid&gridType=jsGrid&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
						data: filter,
						dataType: "json"
					<!--- Note: you can't simply use the xhr done, complete or success methods here. If you do, the 'please wait' dialog will stay up indefinately as jsGrid does not think that the ajax is done. Instead, we must use a promise, ie the 'then' statement like we are doing here. --->
					}).then(function(result) {
						return result.data;
					<!--- Extract any errors. This is a new jQuery promise based function as of jQuery 1.8. --->
					}).fail(function (jqXHR, textStatus, error) {
						<!--- This is a secured function. Display the login screen if there is a 403 response header. --->
						if (jqXHR.status === 403) { 
							createLoginWindow(); 
						} else {//...if (jqXHR.status === 403) { 
							<!--- The full response is: jqXHR.responseText, but we just want to extract the error. --->
							$.when(kendo.ui.ExtAlertDialog.show({ title: "Error while consuming the getCommentsForGrid function", message: error, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }) // or k-ext-error, k-ext-information, k-ext-question, k-ext-warning.  You can also specify height.
								).done(function () {
								<!--- Do nothing --->
							});
						}//...if (jqXHR.status === 403) { 
					});
				},
				updateItem: function(value, item) {
					<!--- alert(mydump(value));//"Approved" => "true" --->
					return $.ajax({
						type: "post",
						url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Comments.cfc?method=updateCommentViaJsGrid&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
						<!--- Pass the needed data. Here we need to see if the comment was approved, and pass the postId to update the database on the back end. --->
						data: {
							<!--- Note: the PostId is not in the grid, but it is within the data that is passed to the grid. Anything coming from the json string that is used to load data is available. --->
							commentId: value.CommentId,
							<!--- Get the value of the checkbox. --->
							approved: value.Approved
						},
						dataType: "json",
						cache: false,
					<!--- Note: you can't simply use the xhr done, complete or success methods here. If you do, the 'please wait' dialog will stay up indefinately as jsGrid does not think that the ajax is done. Instead, we must use a promise, ie the 'then' statement like we are doing here. --->
					}).then(function(result) {
						console.log("done", result);
					<!--- Extract any errors. This is a new jQuery promise based function as of jQuery 1.8. --->
					}).fail(function (jqXHR, textStatus, error) {
						<!--- This is a secured function. Display the login screen if there is a 403 response header. --->
						if (jqXHR.status === 403) { 
							createLoginWindow(); 
						} else {//...if (jqXHR.status === 403) { 
							<!--- The full response is: jqXHR.responseText, but we just want to extract the error. --->
							$.when(kendo.ui.ExtAlertDialog.show({ title: "Error while consuming the updateCommentViaJsGrid function", message: error, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }) // or k-ext-error, k-ext-information, k-ext-question, k-ext-warning.  You can also specify height.
								).done(function () {
								<!--- Do nothing --->
							});
						}//...if (jqXHR.status === 403) {
					
					});//...return $.ajax({
				},
				deleteItem: function(value, item) {
					return $.ajax({
						type: "post",
						url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Comments.cfc?method=deleteCommentViaJsGrid&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
						<!--- Pass the needed data. Here we need to see if the comment was approved, and pass the postId to update the database on the back end. --->
						data: {
							<!--- Pass the commentId to the cfc on the back end. Note: the commentId is not in the grid, but it is within the data that is passed to the grid. Anything coming from the json string that is used to load data is available. --->
							commentId: value.CommentId
						},
						dataType: "json",
						cache: false,
					<!--- Note: you can't simply use the xhr done, complete or success methods here. If you do, the 'please wait' dialog will stay up indefinately as jsGrid does not think that the ajax is done. Instead, we must use a promise, ie the 'then' statement like we are doing here. --->
					}).then(function(result) {
						console.log("done", result);
					<!--- Extract any errors. This is a new jQuery promise based function as of jQuery 1.8. --->
					}).fail(function (jqXHR, textStatus, error) {
						<!--- This is a secured function. Display the login screen if there is a 403 response header. --->
						if (jqXHR.status === 403) { 
							createLoginWindow(); 
						} else {//...if (jqXHR.status === 403) { 
							<!--- The full response is: jqXHR.responseText, but we just want to extract the error. --->
							$.when(kendo.ui.ExtAlertDialog.show({ title: "Error while consuming the deleteCommentViaGrid function", message: error, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }) // or k-ext-error, k-ext-information, k-ext-question, k-ext-warning.  You can also specify height.
								).done(function () {
								<!--- Do nothing --->
							});
						}//...if (jqXHR.status === 403) { 
					});
				},
				onItemEditing: function(args) {
					if(args.item.additionalfield == false) {
						args.cancel = true;
					}
				},
			},
			<!--- After approving or unapproving a comment, the fresh rows, so its Open button follows (2026-12-21). --->
			onItemUpdated: function(args) {
				args.grid.loadData();
			},
			<!--- Fields --->
			fields: [
				{ 
					name: "CommenterFullName", 
					type: "text",
					title: "Commenter",
					editing: false,
					width: (pageWidth*(<cfif session.isMobile>20<cfelse>13</cfif>/100)),
				},
				<cfif not session.isMobile>
				{ name: "PostTitle", 
					type: "text",
					title: "Post",
					editing: false,
					width: (pageWidth*(<cfif session.isMobile>21<cfelse>18</cfif>/100)),
					itemTemplate: function(value, item) {
					  return $('<a></a>').attr("href", "javascript:createAdminInterfaceWindow(6, " + parseInt(item.PostId, 10) + ");").text(value || "");
					}
				},
				</cfif>
				{ 
					name: "Comment", 
					type: "textarea",
					title: "Comment",
					editing: false,
					width: (pageWidth*(<cfif session.isMobile>24<cfelse>20</cfif>/100)),
					itemTemplate: function(value, item) {
						<!--- Shown as plain text (2026-12-19): it used to be inserted as HTML, so markup in an edited comment ran for every admin who opened this grid. --->
					  	return $('<a></a>').attr("href", "javascript:createAdminInterfaceWindow(2, " + parseInt(item.CommentId, 10) + ");").text(cleanCommentString(value || ""));
					}
				},
				<cfif not session.isMobile>
				{ 	
					name: "DatePosted", 
					type: "date",
					title: "Posted",
					editing: false,
					width: (pageWidth*(<cfif session.isMobile>10<cfelse>12</cfif>/100)),
					itemTemplate: function (value, item) {
						<!--- Format the date using the momentJs lib. --->
						return dayjs(item.DatePosted).format('MM/DD/YYYY h:mm A');
					},
				},
				</cfif>
				{ 
					name: "Approved", 
					type: "checkbox",
					<!--- We don't have the room on mobile to put in the approved string. Use a thumbs up icon instead. --->
					title: '<cfif session.isMobile><i class="fas fa-thumbs-up"></i><cfelse>Approved</cfif>',
					width: (pageWidth*(<cfif session.isMobile>5<cfelse>7</cfif>/100)),
					<!---editTemplate: function(value, item) {
						return "<input type='checkbox'>" + item.Approved;
					}--->
				},
				<!--- Reply (2026-11-07): the admin answers the comment in its own window (126). Edit (2026-12-12, owner: a way to edit
				comments): the comment's text in the Markdown comment editor, like the Kendo grid's Edit (editCommentText below). --->
				{
					title: "",
					sorting: false,
					filtering: false,
					editing: false,
					inserting: false,
					<!--- Never narrower than its three buttons (2026-12-21). --->
					width: <cfif session.isMobile>(pageWidth*(14/100))<cfelse>Math.max(pageWidth*(24/100), 250)</cfif>,
					itemTemplate: function(value, item) {
						var edit = $('<button type="button" class="k-button normalFontWeight" title="Change what this comment says (a typo, a code block, a link)"><i class="fas fa-pen"<cfif not session.isMobile> style="margin-right: 7px"</cfif>></i><cfif not session.isMobile>Edit</cfif></button>').on("click", function(e) {
							e.stopPropagation();
							editCommentText(item.CommentId);
						});
						var reply = $('<button type="button" class="k-button normalFontWeight" title="Reply to this comment"><i class="fas fa-reply"<cfif not session.isMobile> style="margin-right: 7px"</cfif>></i><cfif not session.isMobile>Reply</cfif></button>').on("click", function(e) {
							e.stopPropagation();
							createAdminInterfaceWindow(126, item.CommentId);
						});
						<!--- Open (2026-12-21, owner: a way to get to the comment itself): the comment on its post, in a new tab. Only when visitors can see it (models/services/Comments.cfc getShownLink). --->
						var buttons = $('<span style="<cfif session.isMobile>display: block; line-height: 2.6;<cfelse>white-space: nowrap;</cfif>"></span>').append(edit, " ", reply);
						if (item.CommentLink) {
							buttons.append(" ", $('<a class="k-button normalFontWeight" target="_blank" rel="noopener" title="See this comment on its post, in a new tab"><i class="fas fa-external-link-alt"<cfif not session.isMobile> style="margin-right: 7px"</cfif>></i><cfif not session.isMobile>Open</cfif></a>').attr("href", item.CommentLink).on("click", function(e) { e.stopPropagation(); }));
						}
						return buttons;
					}
				},
				{
					type: "control",
					width: (pageWidth*(<cfif session.isMobile>14<cfelse>11</cfif>/100)),
				}

				]
			});
		});
		
		function cleanCommentString(str){
			<!--- Replace the known videos. These are automatically embedded as iframes --->
			var str = removeStrBetween(str, 'iframe');
			<!--- Images... --->
			var str = removeStrBetween(str, "img");
			<!--- and galleries --->
			var str = removeStrBetween(str, "gallery");
			<!--- The text without its markup. DOMParser builds a document that is never shown, so nothing in the comment runs or loads, and a visitor's encoded comment (&lt;b&gt;) comes back as the characters they typed. --->
			var doc = new DOMParser().parseFromString(str, "text/html");
			return truncateWithEllipses($.trim(doc.body.textContent || ""), 125);
		}
		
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
				insertModeButtonTooltip: "Show the row for adding a new comment",
				editButtonTooltip: "Change this row here in the grid",
				deleteButtonTooltip: "Delete this comment",
				searchButtonTooltip: "Search for what you typed in the search row",
				clearFilterButtonTooltip: "Clear the search and show everything",
				insertButtonTooltip: "Add this new comment",
				updateButtonTooltip: "Save the changes to this row",
				cancelEditButtonTooltip: "Throw away the changes to this row",

				editButton: <cfoutput>#showEditButton#</cfoutput>,
				deleteButton: true,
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
	<!--- Edit (2026-12-12): galaxieCommentEdit.js is loaded the first time it's needed (the post pages load it themselves). The grid
	reloads after a save, unless a row is being edited (Approved). --->
	function editCommentText(commentId) {
		var open = function () {
			window.galaxieCommentEdit.open(commentId, "admin", function (answer) {
				var grid = $("#<cfoutput>#gridName#</cfoutput>");
				if (answer && answer.success && answer.message !== "Nothing changed." && !grid.find(".jsgrid-edit-row").length) {
					try { grid.jsGrid("loadData"); } catch (e) {}
				}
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
				var grid = $("#commentGrid");
				if (!grid.length || !grid.is(":visible")) { stop(); return; }
				if (grid.find(".jsgrid-edit-row").length > 0) { return; }
				try { grid.jsGrid("loadData"); } catch (e) {}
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
