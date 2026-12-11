	<cfsilent>
	
	<!---<cfdump var="#application.BlogOptionDbObj#">--->

	<!--- The blog object is already instantiated in the application --->
	<!--- Title and Description --->
	<cfscript>
		blogId = application.BlogDbObj.getBlogId();
		blogName = application.BlogDbObj.getBlogName();
		blogTitle = application.BlogDbObj.getBlogTitle();
		blogDescription = application.BlogDbObj.getBlogDescription();
		// The blog URL contains an index.cfm at the end
		blogUrl = application.BlogDbObj.getBlogUrl();
		isProd = application.BlogDbObj.getIsProd();
		// SEO
		blogMetaKeywords = application.BlogDbObj.getBlogMetaKeywords();
		// Parent Site Links
		parentSiteName = application.BlogDbObj.getBlogParentSiteName();
		parentSiteLink = application.BlogDbObj.getBlogParentSiteUrl();
		// Location and time zone
		locale = application.BlogDbObj.getBlogLocale();
		blogTimeZone = application.BlogDbObj.getBlogTimeZone();
		// The id the time zone dropdown selects. An old numeric setting (eg. -8) maps to the usual zone for it (2026-10-12).
		blogTimeZoneId = application.blog.getBlogTimeZoneId();
		blogServerTimeZone = application.BlogDbObj.getBlogServerTimeZone();
		serverTimeZoneOffset =  application.BlogDbObj.getBlogServerTimeZoneOffset();
		// Database
		blogDsn = application.BlogDbObj.getBlogDsn();
		blogDsnUserName = application.BlogDbObj.getBlogDsnUserName();
		blogDsnPassword = application.BlogDbObj.getBlogDsnPassword();
		blogDBType = application.BlogDbObj.getBlogDatabaseType();
		// The following 3 args are found in the blog ini file. application.blogIniPath, not application.iniFile (2026-10-18): iniFile is relative, so from this window it became includes\windows\C:\...\galaxie.ini.cfm and failed.
		dsn = getProfileString(application.blogIniPath, "default", "dsn");
		dsnUserName = getProfileString(application.blogIniPath, "default", "username");
		dsnPassword = getProfileString(application.blogIniPath, "default", "password");
		// Mail server settings.
		mailServer = application.BlogDbObj.getBlogMailServer();
		mailusername = application.BlogDbObj.getBlogMailServerUserName();
		// The password fields start empty (2026-10-14); saveBlogSettings keeps the saved password when a field is left blank.
		mailpassword = application.BlogDbObj.getBlogMailServerPassword();
		failTo = application.BlogDbObj.getBlogEmailFailToAddress();
		blogEmail = application.BlogDbObj.getBlogEmail();
		ccEmailAddress = application.BlogDbObj.getCcEmailAddress();
		// Algorithm
		saltAlgorithm = application.BlogDbObj.getSaltAlgorithm();
		saltAlgorithmSize = application.BlogDbObj.getSaltAlgorithmSize();
		hashAlgorithm = application.BlogDbObj.getHashAlgorithm();
		// Version
		blogVersion = application.BlogDbObj.getBlogVersion();
		blogVersionName = application.BlogDbObj.getBlogVersionName();
		isProd = application.BlogDbObj.getIsProd();
		blogInstalled = application.BlogDbObj.getBlogInstalled();
		// Unchecking Is Production also turns IndexNow off when this is saved (2026-11-18).
		indexNowOn = application.blog.getIndexNow().isOn();
	</cfscript>
	
	</cfsilent>	
	<style>
		<!--- Hide the default Kendo borders/lines around each item/header/content area for a flat, borderless look. Covers both the older (k-item/k-link/k-content) and newer (k-panelbar-*) Kendo class names, and resets box-shadow/background-image too since some Kendo skins draw the separator line that way instead of with a plain border. Scoped to direct structural children of each item so the real form content (tables, inputs, etc.) nested inside isn't affected. --->
		#blogSettingsPanelBar,
		#blogSettingsPanelBar .k-item,
		#blogSettingsPanelBar .k-link,
		#blogSettingsPanelBar .k-header,
		#blogSettingsPanelBar .k-content,
		#blogSettingsPanelBar .k-panelbar-content,
		#blogSettingsPanelBar .k-panelbar-content-wrapper,
		#blogSettingsPanelBar .k-panelbar-item,
		#blogSettingsPanelBar .k-panelbar-link,
		#blogSettingsPanelBar .k-group,
		#blogSettingsPanelBar > .k-item > *,
		#blogSettingsPanelBar > .k-item > * > * {
			border: none !important;
			box-shadow: none !important;
			background-image: none !important;
		}
		<!--- Admin window look (2026-10-15): the reset above also removes the thin line of the 'border' rows that divide the
		settings in the tables below (td.border.k-content); put it back. --->
		#blogSettingsPanelBar td.border { border-top: 1px solid #ddd !important; }
	</style>
		
	<script>
	// Test buttons (2026-10-23): try the mail or database values typed in the window, and say plainly whether they work.
	$(document).off("click.settingsTest").on("click.settingsTest", ".settingsTest", function () {
		var button = $(this), kind = button.attr("data-test"), result = $("#" + kind + "TestResult");
		var data = kind === "mail"
			? { mailServer: $("#mailServer").val(), mailUserName: $("#mailUserName").val(), mailPassword: $("#mailPassword").val(), blogEmail: $("#blogEmail").val() }
			: { dsn: $("#dsn").val(), dsnUserName: $("#dsnUserName").val(), dsnPassword: $("#dsnPassword").val() };
		data.csrfToken = "<cfoutput>#csrfToken#</cfoutput>";
		button.prop("disabled", true);
		result.html('<blockquote class="k-notification-info"><p>' + (kind === "mail" ? "Sending a test email..." : "Connecting...") + '</p></blockquote>');
		jQuery.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Settings.cfc?method=" + (kind === "mail" ? "testMailSettings" : "testDatabaseSettings"), data: data, dataType: "json", timeout: 60000 })
			.done(function (response) {
				if (typeof response === "string") { try { response = JSON.parse(response); } catch (e) {} }
				var ok = response && response.success;
				result.empty().append($("<blockquote></blockquote>").addClass(ok ? "k-notification-success" : "k-notification-error").append($("<p></p>").text((response && response.message) || "The test could not run.")));
			})
			.fail(function (jqXHR) {
				if (jqXHR.status === 403) { createLoginWindow(); }
				result.empty().append($('<blockquote class="k-notification-error"></blockquote>').append($("<p></p>").text("The test could not run (" + (jqXHR.statusText || "no answer") + ").")));
			})
			.always(function () { button.prop("disabled", false); });
	});

	// Is Production (2026-11-18): a development site doesn't tell the search engines anything, so IndexNow goes off with it.
	$(document).off("change.isProd").on("change.isProd", "#isProd", function () {
		if (this.checked || !<cfoutput>#indexNowOn ? "true" : "false"#</cfoutput>) { return; }
		kendo.ui.ExtAlertDialog.show({ title: "IndexNow will be turned off too", message: "A development site doesn't tell the search engines about its posts, so saving this also turns off IndexNow in Blog Options, Search Engines. When this becomes the live site, check Is Production again and turn IndexNow back on there.", icon: "k-ext-information", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" });
	});

		
		// !!! Note on the validators, all forms need a name attribute, otherwise the positioning of the messages will not work. --->
		$(document).ready(function() {

			var settingsValidator = $("#settingsForm").kendoValidator({
				<!--- Set up custom validation rules --->
				rules: {
					<!--- The theme must be unique. --->
					themeIsUnique:
					function(input){
						<!--- Do not continue if the theme name is found in the currentTheme list --->
						if (input.is("[id='themeName']") && ( listFind( themeList, input.val() ) != 0 ) ){
							<!--- Display an error on the page. --->
							input.attr("data-themeIsUnique-msg", "Theme name already exists");
							<!--- Focus on the current element --->
							$( "#theme" ).focus();
							return false;
						}                                    
						return true;
					},
				}
			}).data("kendoValidator");

			<!--- Invoked when the submit button is clicked. Insted of using '$("form").submit(function(event) {' and 'event.preventDefault();', We are using direct binding here to speed up the event. --->
			var settingsSubmit = $('#settingsSubmit');
			settingsSubmit.on('click', function(e){ 
				
				e.preventDefault();         
				if (settingsValidator.validate()) {
					
					<!--- Open up a please wait dialog --->
					$.when(kendo.ui.ExtWaitDialog.show({ title: "Please wait...", message: "Please wait while we save the data.", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", icon: "k-ext-information" }));

					<!--- Send data to server --->
					setTimeout(function() {
						postSettings();
					}, 250);
					
				} else {

					<!--- 2026-10-14: a missing field is often inside a section that is closed, so nothing looked highlighted. Open
					each section that holds one, name the fields in the message, and go to the first. --->
					var invalidFields = $("#settingsForm").find(".k-invalid");
					var panelBar = $("#blogSettingsPanelBar").data("kendoPanelBar");
					var fieldNames = [];
					invalidFields.each(function(){
						var section = $(this).closest("#blogSettingsPanelBar > li");
						if (panelBar && section.length && !section.hasClass("k-state-active") && !section.hasClass("k-expanded")) { panelBar.expand(section); }
						var labelText = $.trim($('label[for="' + this.id + '"]').first().text()).replace(/:$/, "");
						var name = labelText || this.name;
						if (name && $.inArray(name, fieldNames) == -1) { fieldNames.push(name); }
					});
					setTimeout(function(){
						if (invalidFields.length) { invalidFields[0].scrollIntoView({ block: "center" }); invalidFields.first().focus(); }
					}, 400);
					$.when(kendo.ui.ExtAlertDialog.show({ title: "There are errors", message: "Please correct the highlighted fields and try again" + (fieldNames.length ? ": " + $("<div>").text(fieldNames.join(", ")).html() : "") + ".", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", icon: "k-ext-warning" }) // or k-ext-error, k-ext-question
						).done(function () {
						<!--- Do nothing --->
					});
				}
			});

		});//...document.ready
		
		<!--- Post method on the detail form called from the deptDetailFormValidator method on the detail page. The action variable will either be 'update' or 'insert'. --->
		function postSettings(){

			jQuery.ajax({
				type: 'post', 
				url: '<cfoutput>#application.baseUrl#</cfoutput>/api/Settings.cfc?method=saveBlogSettings&csrfToken=<cfoutput>#csrfToken#</cfoutput>',
				<!--- Serialize the form along with the csrfToken. --->
				data: $('#settingsForm').serialize(),
				dataType: "json",
				success: postSettingsResult, // calls the result function.
				error: function(ErrorMsg) {
					console.log('Error' + ErrorMsg);
				}
			<!--- Extract any errors. This is a new jQuery promise based function as of jQuery 1.8. --->
			}).fail(function (jqXHR, textStatus, error) {
				<!--- Close the wait window that was launched in the calling function. --->
				kendo.ui.ExtWaitDialog.hide();
				<!--- Display the error. The full response is: jqXHR.responseText, but we just want to extract the error. --->
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Error while consuming the saveBlogOptions function", message: error, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }) // or k-ext-error, k-ext-information, k-ext-question, k-ext-warning.  You can also specify height.
					).done(function () {
					
				});		
			});
		};

		function postSettingsResult(response){
			<!--- Close the wait window that was launched in the calling function. --->
			kendo.ui.ExtWaitDialog.hide();
			<!--- Close this window. --->
			$('#settingsWindow').kendoWindow('destroy');
		}
	</script>
		
	<script>
		$(document).ready(function() {
			<!--- Create an accordian style panel for each blog settings section. --->
			$("#blogSettingsPanelBar").kendoPanelBar({
				expandMode: "multiple"
			});
			<!--- Opened at a section, or a field in it (2026-12-11, the admin home's search), like Blog Options:
			createAdminInterfaceWindow(39, 'mailserversettings', 'mailServer'). The key is the section's title without spaces; the
			field is its id, or "h-" and a heading's letters. --->
			<cfif structKeyExists(URL, "optArgs") and reFind("^[A-Za-z]+$", URL.optArgs)>
			(function() {
				var wanted = <cfoutput>#serializeJson(lCase(URL.optArgs))#</cfoutput>;
				var section = $("#blogSettingsPanelBar > li").filter(function() {
					var title = $(this).children(".k-link, .k-panelbar-link, span").first().text();
					return $.trim(title).replace(/[^A-Za-z]/g, "").toLowerCase() === wanted;
				}).first();
				if (!section.length) { return; }
				$("#blogSettingsPanelBar").data("kendoPanelBar").expand(section, false);
				var spot = galaxieSettingSpot(section, <cfoutput>#serializeJson(reFind("^[A-Za-z0-9_-]+$", URL.otherArgs ?: "") ? URL.otherArgs : "")#</cfoutput>);
				var tries = 0;
				var place = setInterval(function() {
					var box = section.closest(".k-window-content");
					var offset = spot.offset().top - box.offset().top - (spot[0] === section[0] ? 0 : 40);
					if (Math.abs(offset - 8) > 4) { box.scrollTop(box.scrollTop() + offset - 8); }
					if (++tries >= 10) { clearInterval(place); }
				}, 250);
				section.closest(".k-window-content").one("wheel touchstart mousedown keydown", function() { clearInterval(place); });
			})();
			</cfif>
		});//..document.ready
	</script>
		
	<form id="settingsForm" action="#" method="post" data-role="validator">
	<input type="hidden" name="csrfToken" id="csrfToken" value="<cfoutput>#csrfToken#</cfoutput>">
	<input type="hidden" name="blogId" id="blogId" value="<cfoutput>#blogId#</cfoutput>">
	<!--- The same side padding as the panel sections below, so every label column lines up. --->
	<div style="padding: 0 15px;">
	<table align="center" class="k-content" width="100%" cellpadding="2" cellspacing="0">
	  <cfsilent>
		<!---The first content class in the table should be empty. --->
		<cfscript>
			thisContentClass = HtmlUtilsObj.getKendoClass('');
			// Set the colspan property for borders
			thisColSpan = "2";
		</cfscript>
	  </cfsilent>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr valign="middle" height="30px">
		<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
			These settings are essential to get your blog up and running. Make sure that your settings are correct before you proceed.
		</td>
	  </tr>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	  <tr valign="middle" height="30px">
		<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
			The Blog Title is the title of your site. This name will be shown on top of the page and will be used as the name of the site by the search engines.
		</td>
	  </tr>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
		<label for="blogTitle">Blog Title:</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input type="textbox" id="blogTitle" name="blogTitle" value="<cfoutput>#blogTitle#</cfoutput>" class="k-textbox" style="width: 95%" required>
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr valign="middle" height="30px">
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width:20%">
			<label for="blogTitle">Blog Title:</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>" style="width:80%">
			<input type="textbox" id="blogTitle" name="blogTitle" value="<cfoutput>#blogTitle#</cfoutput>" class="k-textbox" style="width: 50%" required>
		</td>
	  </tr>
	</cfif>	  
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	  <tr valign="middle" height="30px">
		<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
			The Blog Description is used by the search engines. The search engine will return your site description in the search results so it is vital that it is short and concise. It is generally recommended by various SEO sites that the description should be less than 155 characters.
		</td>
	  </tr>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="blogDescription">Blog Description:</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input type="textbox" name="blogDescription" id="blogDescription" value="<cfoutput>#blogDescription#</cfoutput>" class="k-textbox" style="width:95%" required>
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr valign="middle" height="30px">
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width:20%">
			<label for="blogDescription">Blog Description:</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input type="textbox" name="blogDescription" id="blogDescription" value="<cfoutput>#blogDescription#</cfoutput>" class="k-textbox" style="width:95%" required>
		</td>
	  </tr>
	</cfif>	  
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
		  
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	  <tr valign="middle" height="30px">
		<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
			What is the URL to your blog? The blog URL must contain an index.cfm at the end of the URL (ie- https://www.gregoryalexander.com/index.cfm). Also, if you are using SSL, type in https:// instead of http://. 
		</td>
	  </tr>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="blogUrl">Blog URL:</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input type="text" name="blogUrl" id="blogUrl" value="<cfoutput>#blogUrl#</cfoutput>" class="k-textbox" style="width:75%" required>
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr valign="middle" height="30px">
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width:20%">
			<label for="blogUrl">Blog URL:</label></td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input type="text" name="blogUrl" id="blogUrl" value="<cfoutput>#blogUrl#</cfoutput>" class="k-textbox" style="width:95%" required>
		</td>
	  </tr>
	</cfif>	
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
		
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	  <tr valign="middle" height="30px">
		<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
			Uncheck this box if this is a development site. When unchecked, the site will block incoming robots and not be indexed by the search engines. Make sure that this is checked if you want the site to be indexed.
		</td>
	  </tr>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="isProd">Production Site:</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input class="k-checkbox" type="checkbox" name="isProd" id="isProd" value="1" <cfif isProd>checked</cfif>>
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr valign="middle" height="30px">
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width:20%">
			<label for="isProd">Is Production:</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input class="k-checkbox" type="checkbox" name="isProd" id="isProd" value="1" <cfif isProd>checked</cfif>>
		</td>
	  </tr>
	</cfif>	 
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>

		
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	  <tr valign="middle" height="30px">
		<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
			The meta keywords are used by <b>some</b> of the search engines. However, google no longer uses them. This field is optional. 
		</td>
	  </tr>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	<cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="blogMetaKeywords">SEO Meta Keywords:</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input type="text" name="blogMetaKeywords" id="blogMetaKeywords" value="<cfoutput>##</cfoutput>" class="k-textbox" style="width: 95%">
		</td>
	  </tr>
	<cfelse><!---<cfif session.isMobile>--->
	  <tr valign="middle" height="30px">
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width:20%">
			<label for="blogMetaKeywords">SEO Meta Keywords:</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input type="text" name="blogMetaKeywords" id="blogMetaKeywords" value="<cfoutput>##</cfoutput>" class="k-textbox" style="width: 75%">
		</td>
	  </tr>
	</cfif>	  
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  
	</table>
	</div>
	<br/>
		
	<!---//***********************************************************************************************
						Parent Site
	//************************************************************************************************--->
	<!---//***********************************************************************************************
						Server Time Zone
	//************************************************************************************************--->

	<!--- Invoke the Time Zone cfc --->
	<cfscript>
		TimeZoneObj = createObject("component", application.timeZoneComponentPath);
		// Get the time zone identifier on the server (ie America/Los_Angeles) from the TimeZone component
		serverTimeZoneId = TimeZoneObj.getServerId();
		serverTimeZone = TimeZoneObj.getServerTZ();
		serverTimeZoneData = TimeZoneObj.getTimeZone();
	</cfscript>
		
	<script>
		var tzStrings = [
			{"label":"(GMT-12:00) International Date Line West","value":"Etc/GMT+12"},
			{"label":"(GMT-11:00) Midway Island, Samoa","value":"Pacific/Midway"},
			{"label":"(GMT-10:00) Hawaii","value":"Pacific/Honolulu"},
			{"label":"(GMT-09:00) Alaska","value":"US/Alaska"},
			{"label":"(GMT-08:00) Pacific Time (US & Canada)","value":"America/Los_Angeles"},
			{"label":"(GMT-08:00) Tijuana, Baja California","value":"America/Tijuana"},
			{"label":"(GMT-07:00) Arizona","value":"US/Arizona"},
			{"label":"(GMT-07:00) Chihuahua, La Paz, Mazatlan","value":"America/Chihuahua"},
			{"label":"(GMT-07:00) Mountain Time (US & Canada)","value":"US/Mountain"},
			{"label":"(GMT-06:00) Central America","value":"America/Managua"},
			{"label":"(GMT-06:00) Central Time (US & Canada)","value":"US/Central"},
			{"label":"(GMT-06:00) Guadalajara, Mexico City, Monterrey","value":"America/Mexico_City"},
			{"label":"(GMT-06:00) Saskatchewan","value":"Canada/Saskatchewan"},
			{"label":"(GMT-05:00) Bogota, Lima, Quito, Rio Branco","value":"America/Bogota"},
			{"label":"(GMT-05:00) Eastern Time (US & Canada)","value":"US/Eastern"},
			{"label":"(GMT-05:00) Indiana (East)","value":"US/East-Indiana"},
			{"label":"(GMT-04:00) Atlantic Time (Canada)","value":"Canada/Atlantic"},
			{"label":"(GMT-04:00) Caracas, La Paz","value":"America/Caracas"},
			{"label":"(GMT-04:00) Manaus","value":"America/Manaus"},
			{"label":"(GMT-04:00) Santiago","value":"America/Santiago"},
			{"label":"(GMT-03:30) Newfoundland","value":"Canada/Newfoundland"},
			{"label":"(GMT-03:00) Brasilia","value":"America/Sao_Paulo"},
			{"label":"(GMT-03:00) Buenos Aires, Georgetown","value":"America/Argentina/Buenos_Aires"},
			{"label":"(GMT-03:00) Greenland","value":"America/Godthab"},
			{"label":"(GMT-03:00) Montevideo","value":"America/Montevideo"},
			{"label":"(GMT-02:00) Mid-Atlantic","value":"America/Noronha"},
			{"label":"(GMT-01:00) Cape Verde Is.","value":"Atlantic/Cape_Verde"},
			{"label":"(GMT-01:00) Azores","value":"Atlantic/Azores"},
			{"label":"(GMT+00:00) Casablanca, Monrovia, Reykjavik","value":"Africa/Casablanca"},
			{"label":"(GMT+00:00) Greenwich Mean Time : Dublin, Edinburgh, Lisbon, London","value":"Europe/London"},
			{"label":"(GMT+01:00) Amsterdam, Berlin, Bern, Rome, Stockholm, Vienna","value":"Europe/Amsterdam"},
			{"label":"(GMT+01:00) Belgrade, Bratislava, Budapest, Ljubljana, Prague","value":"Europe/Belgrade"},
			{"label":"(GMT+01:00) Brussels, Copenhagen, Madrid, Paris","value":"Europe/Brussels"},
			{"label":"(GMT+01:00) Sarajevo, Skopje, Warsaw, Zagreb","value":"Europe/Sarajevo"},
			{"label":"(GMT+01:00) West Central Africa","value":"Africa/Lagos"},
			{"label":"(GMT+02:00) Amman","value":"Asia/Amman"},
			{"label":"(GMT+02:00) Athens, Bucharest, Istanbul","value":"Europe/Athens"},
			{"label":"(GMT+02:00) Beirut","value":"Asia/Beirut"},
			{"label":"(GMT+02:00) Cairo","value":"Africa/Cairo"},
			{"label":"(GMT+02:00) Harare, Pretoria","value":"Africa/Harare"},
			{"label":"(GMT+02:00) Helsinki, Kyiv, Riga, Sofia, Tallinn, Vilnius","value":"Europe/Helsinki"},
			{"label":"(GMT+02:00) Jerusalem","value":"Asia/Jerusalem"},
			{"label":"(GMT+02:00) Minsk","value":"Europe/Minsk"},
			{"label":"(GMT+02:00) Windhoek","value":"Africa/Windhoek"},
			{"label":"(GMT+03:00) Kuwait, Riyadh, Baghdad","value":"Asia/Kuwait"},
			{"label":"(GMT+03:00) Moscow, St. Petersburg, Volgograd","value":"Europe/Moscow"},
			{"label":"(GMT+03:00) Nairobi","value":"Africa/Nairobi"},
			{"label":"(GMT+03:00) Tbilisi","value":"Asia/Tbilisi"},
			{"label":"(GMT+03:30) Tehran","value":"Asia/Tehran"},
			{"label":"(GMT+04:00) Abu Dhabi, Muscat","value":"Asia/Muscat"},
			{"label":"(GMT+04:00) Baku","value":"Asia/Baku"},
			{"label":"(GMT+04:00) Yerevan","value":"Asia/Yerevan"},
			{"label":"(GMT+04:30) Kabul","value":"Asia/Kabul"},
			{"label":"(GMT+05:00) Yekaterinburg","value":"Asia/Yekaterinburg"},
			{"label":"(GMT+05:00) Islamabad, Karachi, Tashkent","value":"Asia/Karachi"},
			{"label":"(GMT+05:30) Chennai, Kolkata, Mumbai, New Delhi","value":"Asia/Calcutta"},
			{"label":"(GMT+05:30) Sri Jayawardenapura","value":"Asia/Calcutta"},
			{"label":"(GMT+05:45) Kathmandu","value":"Asia/Katmandu"},
			{"label":"(GMT+06:00) Almaty, Novosibirsk","value":"Asia/Almaty"},
			{"label":"(GMT+06:00) Astana, Dhaka","value":"Asia/Dhaka"},
			{"label":"(GMT+06:30) Yangon (Rangoon)","value":"Asia/Rangoon"},
			{"label":"(GMT+07:00) Bangkok, Hanoi, Jakarta","value":"Asia/Bangkok"},
			{"label":"(GMT+07:00) Krasnoyarsk","value":"Asia/Krasnoyarsk"},
			{"label":"(GMT+08:00) Beijing, Chongqing, Hong Kong, Urumqi","value":"Asia/Hong_Kong"},
			{"label":"(GMT+08:00) Kuala Lumpur, Singapore","value":"Asia/Kuala_Lumpur"},
			{"label":"(GMT+08:00) Irkutsk, Ulaan Bataar","value":"Asia/Irkutsk"},
			{"label":"(GMT+08:00) Perth","value":"Australia/Perth"},
			{"label":"(GMT+08:00) Taipei","value":"Asia/Taipei"},
			{"label":"(GMT+09:00) Osaka, Sapporo, Tokyo","value":"Asia/Tokyo"},
			{"label":"(GMT+09:00) Seoul","value":"Asia/Seoul"},
			{"label":"(GMT+09:00) Yakutsk","value":"Asia/Yakutsk"},
			{"label":"(GMT+09:30) Adelaide","value":"Australia/Adelaide"},
			{"label":"(GMT+09:30) Darwin","value":"Australia/Darwin"},
			{"label":"(GMT+10:00) Brisbane","value":"Australia/Brisbane"},
			{"label":"(GMT+10:00) Canberra, Melbourne, Sydney","value":"Australia/Canberra"},
			{"label":"(GMT+10:00) Hobart","value":"Australia/Hobart"},
			{"label":"(GMT+10:00) Guam, Port Moresby","value":"Pacific/Guam"},
			{"label":"(GMT+10:00) Vladivostok","value":"Asia/Vladivostok"},
			{"label":"(GMT+11:00) Magadan, Solomon Is., New Caledonia","value":"Asia/Magadan"},
			{"label":"(GMT+12:00) Auckland, Wellington","value":"Pacific/Auckland"},
			{"label":"(GMT+12:00) Fiji, Kamchatka, Marshall Is.","value":"Pacific/Fiji"},
			{"label":"(GMT+13:00) Nuku'alofa","value":"Pacific/Tongatapu"}
		]

		var tzInts = [
			{"label":"(GMT-12:00) International Date Line West","value":"-12"},
			{"label":"(GMT-11:00) Midway Island, Samoa","value":"-11"},
			{"label":"(GMT-10:00) Hawaii","value":"-10"},
			{"label":"(GMT-09:00) Alaska","value":"-9"},
			{"label":"(GMT-08:00) Pacific Time (US & Canada)","value":"-8"},
			{"label":"(GMT-08:00) Tijuana, Baja California","value":"-8"},
			{"label":"(GMT-07:00) Arizona","value":"-7"},
			{"label":"(GMT-07:00) Chihuahua, La Paz, Mazatlan","value":"-7"},
			{"label":"(GMT-07:00) Mountain Time (US & Canada)","value":"-7"},
			{"label":"(GMT-06:00) Central America","value":"-6"},
			{"label":"(GMT-06:00) Central Time (US & Canada)","value":"-6"},
			{"label":"(GMT-05:00) Bogota, Lima, Quito, Rio Branco","value":"-5"},
			{"label":"(GMT-05:00) Eastern Time (US & Canada)","value":"-5"},
			{"label":"(GMT-05:00) Indiana (East)","value":"-5"},
			{"label":"(GMT-04:00) Atlantic Time (Canada)","value":"-4"},
			{"label":"(GMT-04:00) Caracas, La Paz","value":"-4"},
			{"label":"(GMT-04:00) Manaus","value":"-4"},
			{"label":"(GMT-04:00) Santiago","value":"-4"},
			{"label":"(GMT-03:30) Newfoundland","value":"-3.5"},
			{"label":"(GMT-03:00) Brasilia","value":"-3"},
			{"label":"(GMT-03:00) Buenos Aires, Georgetown","value":"-3"},
			{"label":"(GMT-03:00) Greenland","value":"-3"},
			{"label":"(GMT-03:00) Montevideo","value":"-3"},
			{"label":"(GMT-02:00) Mid-Atlantic","value":"-2"},
			{"label":"(GMT-01:00) Cape Verde Is.","value":"-1"},
			{"label":"(GMT-01:00) Azores","value":"-1"},
			{"label":"(GMT+00:00) Casablanca, Monrovia, Reykjavik","value":"0"},
			{"label":"(GMT+00:00) Greenwich Mean Time : Dublin, Edinburgh, Lisbon, London","value":"0"},
			{"label":"(GMT+01:00) Amsterdam, Berlin, Bern, Rome, Stockholm, Vienna","value":"1"},
			{"label":"(GMT+01:00) Belgrade, Bratislava, Budapest, Ljubljana, Prague","value":"1"},
			{"label":"(GMT+01:00) Brussels, Copenhagen, Madrid, Paris","value":"1"},
			{"label":"(GMT+01:00) Sarajevo, Skopje, Warsaw, Zagreb","value":"1"},
			{"label":"(GMT+01:00) West Central Africa","value":"1"},
			{"label":"(GMT+02:00) Amman","value":"2"},
			{"label":"(GMT+02:00) Athens, Bucharest, Istanbul","value":"2"},
			{"label":"(GMT+02:00) Beirut","value":"2"},
			{"label":"(GMT+02:00) Cairo","value":"2"},
			{"label":"(GMT+02:00) Harare, Pretoria","value":"2"},
			{"label":"(GMT+02:00) Helsinki, Kyiv, Riga, Sofia, Tallinn, Vilnius","value":"2"},
			{"label":"(GMT+02:00) Jerusalem","value":"2"},
			{"label":"(GMT+02:00) Minsk","value":"2"},
			{"label":"(GMT+02:00) Windhoek","value":"2"},
			{"label":"(GMT+03:00) Kuwait, Riyadh, Baghdad","value":"3"},
			{"label":"(GMT+03:00) Moscow, St. Petersburg, Volgograd","value":"3"},
			{"label":"(GMT+03:00) Nairobi","value":"3"},
			{"label":"(GMT+03:00) Tbilisi","value":"3"},
			{"label":"(GMT+03:30) Tehran","value":"3.5"},
			{"label":"(GMT+04:00) Abu Dhabi, Muscat","value":"4"},
			{"label":"(GMT+04:00) Baku","value":"4"},
			{"label":"(GMT+04:00) Yerevan","value":"4"},
			{"label":"(GMT+04:30) Kabul","value":"4.5"},
			{"label":"(GMT+05:00) Yekaterinburg","value":"5"},
			{"label":"(GMT+05:00) Islamabad, Karachi, Tashkent","value":"5"},
			{"label":"(GMT+05:30) Sri Jayawardenapura","value":"5.5"},
			{"label":"(GMT+05:30) Chennai, Kolkata, Mumbai, New Delhi","value":"5.5"},
			{"label":"(GMT+05:45) Kathmandu","value":"5.75"},
			{"label":"(GMT+06:00) Almaty, Novosibirsk","value":"6"},{"label":"(GMT+06:00) Astana, Dhaka","value":"6"},
			{"label":"(GMT+06:30) Yangon (Rangoon)","value":"6.5"},
			{"label":"(GMT+07:00) Bangkok, Hanoi, Jakarta","value":"7"},
			{"label":"(GMT+07:00) Krasnoyarsk","value":"7"},
			{"label":"(GMT+08:00) Beijing, Chongqing, Hong Kong, Urumqi","value":"8"},
			{"label":"(GMT+08:00) Kuala Lumpur, Singapore","value":"8"},
			{"label":"(GMT+08:00) Irkutsk, Ulaan Bataar","value":"8"},
			{"label":"(GMT+08:00) Perth","value":"8"},
			{"label":"(GMT+08:00) Taipei","value":"8"},
			{"label":"(GMT+09:00) Osaka, Sapporo, Tokyo","value":"9"},
			{"label":"(GMT+09:00) Seoul","value":"9"},
			{"label":"(GMT+09:00) Yakutsk","value":"9"},
			{"label":"(GMT+09:30) Adelaide","value":"9.5"},
			{"label":"(GMT+09:30) Darwin","value":"9.5"},
			{"label":"(GMT+10:00) Brisbane","value":"10"},
			{"label":"(GMT+10:00) Canberra, Melbourne, Sydney","value":"10"},
			{"label":"(GMT+10:00) Hobart","value":"10"},
			{"label":"(GMT+10:00) Guam, Port Moresby","value":"10"},
			{"label":"(GMT+10:00) Vladivostok","value":"10"},
			{"label":"(GMT+11:00) Magadan, Solomon Is., New Caledonia","value":"11"},
			{"label":"(GMT+12:00) Auckland, Wellington","value":"12"},
			{"label":"(GMT+12:00) Fiji, Kamchatka, Marshall Is.","value":"12"},
			{"label":"(GMT+13:00) Nuku'alofa","value":"13"}
		]	
		
		<!--- My timezone dropdown --->
		var blogTimeZone = $("#blogTimeZone").kendoDropDownList({
			<!--- cascadeFrom: "agencyRateCompanyCode", --->
			optionLabel: "Select...",
			dataTextField: "label",
			dataValueField: "value",
			filter: "contains",
			<!--- 2026-10-12: real time zone ids (tzStrings), so the blog's clock follows daylight saving time. This used tzInts,
			bare numbers of hours that can't (see blog.cfc's getBlogTimeZoneId, which still reads an old number). --->
			dataSource: tzStrings,
			change: onBlogTimeZoneChange,
		}).data("kendoDropDownList");

		<!--- Set default value by the value (this is used when the container is populated via the datasource). --->
		var blogTimeZone = $("#blogTimeZone").data("kendoDropDownList");
		blogTimeZone.value( <cfoutput>'#blogTimeZoneId#'</cfoutput> );
		
		<!--- Server timezone dropdown --->
		var serverTimeZone = $("#serverTimeZone").kendoDropDownList({
			<!--- cascadeFrom: "agencyRateCompanyCode", --->
			optionLabel: "Select...",
			dataTextField: "label",
			dataValueField: "value",
			filter: "contains",
			dataSource: tzInts,
			change: onServerTimeZoneChange
		}).data("kendoDropDownList");

		<!--- Set default value by the value (this is used when the container is populated via the datasource). Use
		the saved server time zone (application.BlogDbObj.getBlogServerTimeZone(), loaded above into
		blogServerTimeZone) when one has actually been saved - falling back to the live server/JVM offset
		(serverTimeZoneData.offset) only on a fresh install where nothing has been saved yet. Previously this always
		used the live JVM offset, so a saved selection appeared to silently revert on every reload. --->
		var serverTimeZone = $("#serverTimeZone").data("kendoDropDownList");
		serverTimeZone.value(<cfoutput>'#(len(trim(blogServerTimeZone)) ? blogServerTimeZone : serverTimeZoneData.offset)#'</cfoutput>);
	<cfif len(blogTimeZone)>
		<!--- Prompt a change event to populate the hidden field --->
		serverTimeZone.trigger("change");
	<cfelse>
		<!--- Disable the server timezone dropdown menu if the blog time zone is not selected --->
		serverTimeZone.enable(false);
	</cfif>
		
		<!--- Hours from UTC right now for a time zone id (eg. America/Los_Angeles is -7 in summer, -8 in winter), or for an old
		numeric setting. Only used to fill in the Server Time Zone Offset box, which the blog's clock no longer needs when a time
		zone is selected (2026-10-12). --->
		function timeZoneOffsetHoursNow(timeZone){
			if (timeZone === undefined || timeZone === null || timeZone === "") return 0;
			if (!isNaN(parseFloat(timeZone)) && isFinite(timeZone)) return parseFloat(timeZone);
			try {
				var now = new Date();
				var inZone = new Date(now.toLocaleString("en-US", { timeZone: timeZone }));
				var inUtc = new Date(now.toLocaleString("en-US", { timeZone: "UTC" }));
				return (inZone - inUtc) / 3600000;
			} catch (error) {
				return 0;
			}
		}

		<!--- Calculate the server offset by the blog time. --->
		function onBlogTimeZoneChange(e){
		<cfif !len(blogTimeZone)>
			<!--- When the blog time zone was selected for the first time, enable the server time zone dropdown menu --->
			var serverTimeZone = $("#serverTimeZone").data("kendoDropDownList");
			serverTimeZone.enable(true);
		</cfif>
			<!--- Get the selected blog time zone value --->
			blogTimeZone = this.value();
			<!--- Set the value of the hidden form --->
			$("#blogTimeZoneValue").val(blogTimeZone);	
			<!--- Get the server timezone --->
			serverTimeZone = $("#serverTimeZoneValue").val();			
			<!--- Calculate the offset --->
			serverTimeZoneOffset = Math.round(timeZoneOffsetHoursNow(blogTimeZone) - parseFloat(serverTimeZone));
			if (isNaN(serverTimeZoneOffset)) serverTimeZoneOffset = 0;
			<!--- And populate the server time offset container --->
			$("#serverTimeZoneOffset").val(serverTimeZoneOffset);
			
		}//...function onBlogTimeZoneChange(e)
		
		<!--- Calculate the server offset by the server time. --->
		function onServerTimeZoneChange(e){
			<!--- Get the value --->
			serverTimeZone = this.value();
			<!--- Update the hidden form value --->
			$("#serverTimeZoneValue").val(serverTimeZone);
			<!--- Get the blog timezone --->
			var blogTimeZone = $("#blogTimeZone").data("kendoDropDownList");
			blogTimeZoneValue = blogTimeZone.value();
			<!--- Calculate the offset --->
			serverTimeZoneOffset = Math.round(timeZoneOffsetHoursNow(blogTimeZoneValue) - parseFloat(serverTimeZone));
			if (isNaN(serverTimeZoneOffset)) serverTimeZoneOffset = 0;
			<!--- And populate the server time offset container --->
			$("#serverTimeZoneOffset").val(serverTimeZoneOffset);
		}//...function onBlogTimeZoneChange(e)
			  
	</script>	
	<ul id="blogSettingsPanelBar">
	<li>
		Parent Site Name and Link
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content" width="100%" cellpadding="2" cellspacing="0">
			
		  <cfsilent>
			<!---The first content class in the table should be empty. --->
			<cfscript>
				thisContentClass = HtmlUtilsObj.getKendoClass('');
				// Set the colspan property for borders
				thisColSpan = "2";
			</cfscript>
		  </cfsilent>
	
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
			  	If this blog is part of a bigger site, enter the parent site name and link. This setting will allow the user to click on the icon at the top of the page to get back to your main site and will place a link inside of the menu to navigate to the parent site. These settings are optional.
			  </td>
		  </tr>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="parentSiteName">Parent Site Name:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="text" id="parentSiteName" name="parentSiteName" value="<cfoutput>#parentSiteName#</cfoutput>" class="k-textbox" style="width: 95%" /> 
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="parentSiteName">Parent Site Name:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 80%">
				<input type="text" id="parentSiteName" name="parentSiteName" value="<cfoutput>#parentSiteName#</cfoutput>" class="k-textbox" style="width: 50%" />    
			</td>
		  </tr>
		</cfif>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <cfsilent>
		  <!--- Set the class for alternating rows. --->
		  <!---After the first row, the content class should be the current class. --->
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  </cfsilent>
			 
		  <tr height="2px">
		  	<td align="left" valign="bottom" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		 <cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="parentSiteLink">Parent Site Link</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="text" name="parentSiteLink" id="parentSiteLink" value="<cfoutput>#parentSiteLink#</cfoutput>" class="k-textbox" style="width: 95%">
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>---> 
		  <tr>
		  	<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">eg. https://www.example.com</td>
		  </tr>
		  <tr height="2px">
		  	<td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr valign="middle" height="30px">
			<td valign="bottom" align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
				<label for="parentSiteLink">Parent Site Link</label>
			</td>
			<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="text" name="parentSiteLink" id="parentSiteLink" value="<cfoutput>#parentSiteLink#</cfoutput>" class="k-textbox" style="width: 95%">
			</td>
		  </tr>
		</cfif>
		  <!-- Border -->
		  <tr height="2px">
			<td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		
		</table>
	</div>
	</div>
	</li>
			
		
	<li>
		Server Time Zone
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content" width="100%" cellpadding="2" cellspacing="0">
		  <input type="hidden" name="blogTimeZoneValue" id="blogTimeZoneValue" value="<cfoutput>#blogTimeZone#</cfoutput> ">
		  <input type="hidden" name="serverTimeZoneValue" id="serverTimeZoneValue" value="<cfoutput>#(len(trim(blogServerTimeZone)) ? blogServerTimeZone : serverTimeZoneData.offset)#</cfoutput>">
		  <cfsilent>
			<!---The first content class in the table should be empty. --->
			<cfscript>
				thisContentClass = HtmlUtilsObj.getKendoClass('');
				// Set the colspan property for borders
				thisColSpan = "2";
			</cfscript>
		  </cfsilent>
			 
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
			  	Choose your own time zone, where you write and publish, which may differ from where your server is. Post dates, scheduled posts and the feeds use it, and it follows daylight saving time automatically. The blog works out the difference from the server's own clock, so the Server Time Zone and Server Time Zone Offset below are only used if no time zone is chosen here.
			  </td>
		  </tr>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">Current Blog Time:</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>"><cfoutput>#dateTimeFormat(application.blog.blogNow(), "medium")#</cfoutput><span class="k-form-hint">Refresh the window to get the current time.</span></td>
		  </tr>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="blogTimeZone">Your time-zone:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<select id="blogTimeZone" name="blogTimeZone" style="width:95%"></select>
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>---> 
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="blogTimeZone">Your time-zone:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<select id="blogTimeZone" name="blogTimeZone" style="width:50%"></select>
			</td>
		  </tr>
		</cfif>	  
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <cfsilent>
		  <!--- Set the class for alternating rows. --->
		  <!---After the first row, the content class should be the current class. --->
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  </cfsilent>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="serverTimeZone">Server Time Zone:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<select id="serverTimeZone" name="serverTimeZone" style="width:95%"></select>
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>---> 
		  <tr>
		  	<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">Only used when no time zone is chosen above.</td>
		  </tr>
		  <tr height="2px">
		  	<td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="serverTimeZone">Server Time Zone:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<select id="serverTimeZone" name="serverTimeZone" style="width:50%"></select>
			</td>
		  </tr>
		</cfif>	
		  <!-- Border -->
		  <tr height="2px">
			<td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <cfsilent>
		  <!--- Set the class for alternating rows. --->
		  <!---After the first row, the content class should be the current class. --->
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  </cfsilent>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="serverTimeZoneOffset">Server Time Zone Offset:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="number" id="serverTimeZoneOffset" name="serverTimeZoneOffset" value="<cfoutput>#serverTimeZoneOffset#</cfoutput>" min="-12" max="13" step="1" class="k-textbox" required> 
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>---> 
		  <tr>
		  	<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">Hours between your time zone and the server's.</td>
		  </tr>
		  <tr height="2px">
		  	<td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="serverTimeZoneOffset">Server Time Zone Offset:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="number" id="serverTimeZoneOffset" name="serverTimeZoneOffset" value="<cfoutput>#serverTimeZoneOffset#</cfoutput>" min="-12" max="13" step="1" class="k-textbox" required>
			</td>
		  </tr>
		</cfif>
		</table>
	</div>
	</div>
	</li>
			  
	<!---//***********************************************************************************************
						Database connectivity
	//************************************************************************************************--->
				
	<li>
		Database Connectivity
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content" width="100%" cellpadding="2" cellspacing="0">
			
		  <cfsilent>
			<!---The first content class in the table should be empty. --->
			<cfscript>
				thisContentClass = HtmlUtilsObj.getKendoClass('');
				// Set the colspan property for borders
				thisColSpan = "2";
			</cfscript>
		  </cfsilent>
			 
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
			  	The database credentials should be provided for by your DBA or your hosting provider. The ColdFusion DSN is required but the other database settings are optional.
			  </td>
		  </tr>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="dsn">ColdFusion Database DSN:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="text" name="dsn" id="dsn" value="<cfoutput>#blogDsn#</cfoutput>" class="k-textbox" style="width: 95%" required />
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
		  	<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">The data source name set up in the ColdFusion or Lucee administrator.</td>
		  </tr>
		  <tr height="2px">
		  	<td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="dsn">Database DSN:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="text" name="dsn" id="dsn" value="<cfoutput>#blogDsn#</cfoutput>" class="k-textbox" style="width: 50%" required />
			</td>
		  </tr>
		</cfif>		
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <cfsilent>
		  <!--- Set the class for alternating rows. --->
		  <!---After the first row, the content class should be the current class. --->
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  </cfsilent>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="dsnUserName">DSN User Name:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="text" name="dsnUserName" id="dsnUserName" value="<cfoutput>#blogDsnUserName#</cfoutput>" class="k-textbox" style="width: 95%" />
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="dsnUserName">DSN User Name:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="text" name="dsnUserName" id="dsnUserName" value="<cfoutput>#blogDsnUserName#</cfoutput>" class="k-textbox" style="width: 50%" /><span class="k-form-hint">Optional</span>
			</td>
		  </tr>
		</cfif>	  
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <cfsilent>
		  <!--- Set the class for alternating rows. --->
		  <!---After the first row, the content class should be the current class. --->
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  </cfsilent>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="dsnPassword">DSN Password:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="password" name="dsnPassword" id="dsnPassword" autocomplete="new-password" value="" placeholder="<cfif len(blogDsnPassword)>Saved - leave blank to keep it</cfif>" class="k-textbox" style="width: 95%" />
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="dsnPassword">DSN Password:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="password" name="dsnPassword" id="dsnPassword" autocomplete="new-password" value="" placeholder="<cfif len(blogDsnPassword)>Saved - leave blank to keep it</cfif>" class="k-textbox" style="width: 50%" /><span class="k-form-hint">Optional</span>
			</td>
		  </tr>
		</cfif>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		
		<!--- Test button (2026-10-23, owner): tries the values typed above before they are saved (ProxyController.cfc testDatabaseSettings). --->
		  <tr>
			<td colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>" style="padding: 8px 12px;">
				<button type="button" class="k-button settingsTest" data-test="database" title="Check that the blog can reach its database with these values">Test the database connection</button> <span class="k-form-hint">Uses the values above, before you save.</span>
				<div class="settingsTestResult" id="databaseTestResult"></div>
			</td>
		  </tr>
		</table>
	</div>
	</div>
	</li>
			  
	<!---//***********************************************************************************************
						Mail Server Settings
	//************************************************************************************************--->
				
	<li>
		Mail Server Settings
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content" width="100%" cellpadding="2" cellspacing="0">
			
		  <cfsilent>
			<!---The first content class in the table should be empty. --->
			<cfscript>
				thisContentClass = HtmlUtilsObj.getKendoClass('');
				// Set the colspan property for borders
				thisColSpan = "2";
			</cfscript>
		  </cfsilent>
			 
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
			  	Please get the mail server settings from your server administrator or your hosting provider. All of these settings are necessary.
			  </td>
		  </tr>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <cfsilent>
		  <!--- Set the class for alternating rows. --->
		  <!---After the first row, the content class should be the current class. --->
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  </cfsilent>
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="mailServer">Mail Server:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="textbox" name="mailServer" id="mailServer" value="<cfoutput>#mailServer#</cfoutput>" class="k-textbox" style="width: 50%" required />
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="mailServer">Mail Server:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="textbox" name="mailServer" id="mailServer" value="<cfoutput>#mailServer#</cfoutput>" class="k-textbox" style="width: 50%" required /><span class="k-form-hint">eg. smtp.example.com</span>
			</td>
		  </tr>
		</cfif>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <cfsilent>
		  <!--- Set the class for alternating rows. --->
		  <!---After the first row, the content class should be the current class. --->
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  </cfsilent>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="mailUserName">Mail User Name:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="text" name="mailUserName" id="mailUserName" value="<cfoutput>#mailUserName#</cfoutput>" class="k-textbox" style="width: 95%" required/>
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="mailUserName">Mail User Name:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="text" name="mailUserName" id="mailUserName" value="<cfoutput>#mailUserName#</cfoutput>" class="k-textbox" style="width: 50%" required/>
			</td>
		  </tr>
		</cfif>	  
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <cfsilent>
		  <!--- Set the class for alternating rows. --->
		  <!---After the first row, the content class should be the current class. --->
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  </cfsilent>
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="mailPassword">Mail Password:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="password" name="mailPassword" id="mailPassword" autocomplete="new-password" value="" placeholder="<cfif len(mailPassword)>Saved - leave blank to keep it</cfif>" class="k-textbox" style="width: 95%" />
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="mailPassword">Mail Password:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="password" name="mailPassword" id="mailPassword" autocomplete="new-password" value="" placeholder="<cfif len(mailPassword)>Saved - leave blank to keep it</cfif>" class="k-textbox" style="width: 50%" /> 
			</td>
		  </tr>
		</cfif>	  
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <cfsilent>
		  <!--- Set the class for alternating rows. --->
		  <!---After the first row, the content class should be the current class. --->
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  </cfsilent>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="failTo">Mail Failto Address:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="text" name="failTo" id="failTo" value="<cfoutput>#failTo#</cfoutput>" class="k-textbox" style="width: 95%" />
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
		  	<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">Undeliverable mail is reported to this address.</td>
		  </tr>
		  <tr height="2px">
		  	<td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="failTo">Mail Failto Address:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="text" name="failTo" id="failTo" value="<cfoutput>#failTo#</cfoutput>" class="k-textbox" style="width: 50%" />
			</td>
		  </tr>
		</cfif>	  
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <cfsilent>
		  <!--- Set the class for alternating rows. --->
		  <!---After the first row, the content class should be the current class. --->
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  </cfsilent>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="blogEmail">Blog Email Address:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="email" name="blogEmail" id="blogEmail" value="<cfoutput>#blogEmail#</cfoutput>" class="k-textbox" style="width: 95%" />
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
		  	<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">Where the blog sends you notices, eg. new comments.</td>
		  </tr>
		  <tr height="2px">
		  	<td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="blogEmail">Blog Email Address:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="email" name="blogEmail" id="blogEmail" value="<cfoutput>#blogEmail#</cfoutput>" class="k-textbox" style="width: 50%" />
			</td>
		  </tr>
		</cfif>	  
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <cfsilent>
		  <!--- Set the class for alternating rows. --->
		  <!---After the first row, the content class should be the current class. --->
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  </cfsilent>
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
			  	You may carbon copy all blog email to another email address. This field is optional.
			  </td>
		  </tr>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="ccEmailAddress">CC Email:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="email" name="ccEmailAddress" id="ccEmailAddress" value="<cfoutput>#ccEmailAddress#</cfoutput>" class="k-textbox" style="width: 95%" />
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="ccEmailAddress">CC Email Address:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="email" name="ccEmailAddress" id="ccEmailAddress" value="<cfoutput>#ccEmailAddress#</cfoutput>" class="k-textbox" style="width: 50%" /> <span class="k-form-hint">Optional</span>
			</td>
		  </tr>
		</cfif>	 
			  
		  <!-- Border -->
		  <tr height="2px">
			<td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<!--- Test button (2026-10-23, owner): tries the values typed above before they are saved (ProxyController.cfc testMailSettings).
		  Its own color, apart from the CC address (2026-12-10, owner). --->
		  <cfsilent><cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)></cfsilent>
		  <tr height="1px"><td colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td></tr>
		  <tr>
			<td colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>" style="padding: 8px 12px;">
				<button type="button" class="k-button settingsTest" data-test="mail" title="Email the Blog Email Address using the values above">Send a test email</button> <span class="k-form-hint">Sends a short email to the Blog Email Address with the values above, before you save.</span>
				<div class="settingsTestResult" id="mailTestResult"></div>
			</td>
		  </tr>
		</table>
	</div>
	</div>
	</li>
	</ul>

	<!--- The Submit area has a line above it, apart from the form (2026-12-10, owner); Notes below has its own line. --->
	<div style="margin-top: 16px; padding: 14px 0 6px; border-top: 1px solid rgba(128,128,128,.45);">
		<button id="settingsSubmit" name="settingsSubmit" class="k-button k-primary" type="button">Submit</button>
	</div>

	<!--- Notes (2026-10-22): a private note on these settings, at the bottom of the window. --->
	<cfscript>
		notesKind = "blogSettings";
		notesItemId = 1;
		notesLayout = "div";
	</cfscript><cfinclude template="adminNotes.cfm">