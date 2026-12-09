	<!---<cfdump var="#application.BlogOptionDbObj#">--->
			
	<!--- Blog options --->
	<cfset maxEntries = application.BlogOptionDbObj.getEntriesPerBlogPage()>
	<cfset commentModeration = application.BlogOptionDbObj.getBlogModerated()>
	<cfset UseCaptcha = application.BlogOptionDbObj.getUseCaptcha()>
	<cfset gravatarsAllowed = application.BlogOptionDbObj.getAllowGravatar()>
	<!--- Get the blog options from the Blog Option object --->
	<cfset blogOptionId = application.BlogOptionDbObj.getBlogOptionId()>
	<cfset jQueryCDNPath = application.BlogOptionDbObj.getJQueryCDNPath()>
	<cfset kendoCommercial = application.BlogOptionDbObj.getKendoCommercial()>
	<cfset kendoFolderPath = application.BlogOptionDbObj.getKendoFolderPath()>
	<cfset deferKendoCommercialOnPublicSite = application.deferKendoCommercialOnPublicSite>
	<cfset useSsl = application.BlogOptionDbObj.getUseSsl()>
	<cfset serverRewriteRuleInPlace = application.BlogOptionDbObj.getServerRewriteRuleInPlace()>
	<cfset deferScriptsAndCss = application.BlogOptionDbObj.getDeferScriptsAndCss()>
	<cfset minimizeCode = application.BlogOptionDbObj.getMinimizeCode()>
	<cfset disableCache = application.BlogOptionDbObj.getDisableCache()>
	<cfset includeGsap = application.BlogOptionDbObj.getIncludeGsap()>
	<cfset includeDisqus = application.BlogOptionDbObj.getIncludeDisqus()>
	<cfset defaultMediaPlayer = application.BlogOptionDbObj.getDefaultMediaPlayer()>
	<cfset backgroundImageResolution = application.BlogOptionDbObj.getBackgroundImageResolution()>
	<cfset googleAnalyticsString = application.BlogOptionDbObj.getGoogleAnalyticsString()>
	<!--- Note: the API for Disqus changed recently, now we only need the blog identifier and the API Key. I am keeping the secret field for potential future use --->
	<cfset disqusBlogIdentifier = application.BlogOptionDbObj.getDisqusBlogIdentifier()>
	<cfset disqusApiKey = application.BlogOptionDbObj.getDisqusApiKey()>
	<cfset disqusApiSecret = application.BlogOptionDbObj.getDisqusApiSecret()>
	<!--- The following 3 Disqus vars are no longer needed. --->
	<cfset disqusAuthTokenKey = application.BlogOptionDbObj.getDisqusAuthTokenKey()>
	<cfset disqusAuthUrl = application.BlogOptionDbObj.getDisqusAuthUrl()>
	<cfset disqusAuthTokenUrl = application.BlogOptionDbObj.getDisqusAuthTokenUrl()>
	<cfset azureMapsApiKey = application.BlogOptionDbObj.getAzureMapsApiKey()>
	<cfset bingMapsApiKey = application.BlogOptionDbObj.getBingMapsApiKey()>
	<cfset facebookAppId = application.BlogOptionDbObj.getFacebookAppId()>
	<cfset twitterAppId = application.BlogOptionDbObj.getTwitterAppId()>
	<cfset defaultImageQuality = application.BlogOptionDbObj.getDefaultImageQuality()>
	<cfset videoMaxFileSizeMB = application.BlogOptionDbObj.getVideoMaxFileSizeMB()>
	<cfset noImageFallbackMode = application.BlogOptionDbObj.getNoImageFallbackMode()>
	<!--- 5.0: how post heroes are shown; an older 'scene' means held (Renderer.cfc getPostHeroStyle). --->
	<cfset postHeroStyle = createObject("component", application.rendererComponentPath).getPostHeroStyle("")>
	<cfset heroCarouselImageCount = application.BlogOptionDbObj.getHeroCarouselImageCount()>
	<cfset heroPoolDisplayMode = application.BlogOptionDbObj.getHeroPoolDisplayMode()>
	<!--- The generated pictures' shapes and motion (11-03): settings, read here and saved by saveBlogOptions. --->
	<cfset fallbackArtShapes = application.events.getSetting(0, "fallbackArtShapes", "straight")>
	<cfset fallbackArtMotion = application.events.getSetting(0, "fallbackArtMotion", "")>
	<cfset fallbackArtSpeed = application.events.getSetting(0, "fallbackArtSpeed", "")>
	<cfset releasedPostEmailMode = application.blog.getReleasedPostEmailMode()>
	<!--- Payments (2026-10-14): never includes a secret - see Payments.cfc getSettings. --->
	<cfset paymentSettings = application.payments.getSettings()>
	<!--- Member accounts (2026-10-15) - see Members.cfc. --->
	<cfset memberSettings = application.members.getSettings()>
	<!--- Liked by (2026-12-07, owner): names on comment likes. Saved after the rest of Blog Options, through api/Comments.cfc saveCommentLikeNames. --->
	<cftry>
		<cfset commentLikeNamesOn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.CommentReactions" : "models.CommentReactions").init().namesOn()>
		<cfcatch type="any"><cfset commentLikeNamesOn = true></cfcatch>
	</cftry>
	<!--- Live Updates (2026-11-07) - see blog.cfc getLiveUpdates. --->
	<cfset liveUpdateSettings = application.blog.visitors.getLiveUpdates()>
	<cfset paymentCurrencies = application.payments.getCurrencies()>
	<cfset paymentStatus = application.payments.getStatus()>
		
	<!--- The azureMapsApiKey is a new variable and it may be null. --->
	<cfif !isDefined("azureMapsApiKey")>
		<cfset azureMapsApiKey = "">
	</cfif>
		
	<style>
		<!--- Hide the default Kendo borders/lines around each item/header/content area for a flat, borderless look. Covers both the older (k-item/k-link/k-content) and newer (k-panelbar-*) Kendo class names, and resets box-shadow/background-image too since some Kendo skins draw the separator line that way instead of with a plain border. Scoped to direct structural children of each item so the real form content (tables, inputs, etc.) nested inside isn't affected. --->
		#blogOptionsPanelBar,
		#blogOptionsPanelBar .k-item,
		#blogOptionsPanelBar .k-link,
		#blogOptionsPanelBar .k-header,
		#blogOptionsPanelBar .k-content,
		#blogOptionsPanelBar .k-panelbar-content,
		#blogOptionsPanelBar .k-panelbar-content-wrapper,
		#blogOptionsPanelBar .k-panelbar-item,
		#blogOptionsPanelBar .k-panelbar-link,
		#blogOptionsPanelBar .k-group,
		#blogOptionsPanelBar > .k-item > *,
		#blogOptionsPanelBar > .k-item > * > * {
			border: none !important;
			box-shadow: none !important;
			background-image: none !important;
		}
		<!--- Admin window look (2026-10-15): the reset above also removes the thin line of the 'border' rows that divide the
		settings in the tables below (td.border.k-content); put it back. --->
		#blogOptionsPanelBar td.border { border-top: 1px solid #ddd !important; }

		<!--- The compression slider's track - a visual "smaller file <-> higher quality" cue, red fading to green
		left to right, matching the 0.1-1.0 min/max the slider itself is initialized with above. Kendo draws its
		own default track first; this overrides it. --->
		#defaultImageQuality .k-slider-track {
			background: linear-gradient(to right, #d9534f, #f0ad4e, #5cb85c) !important;
			height: 6px;
		}
	</style>

	<script>
	// Stripe key test buttons (2026-10-23): one per mode; a line for each check, checked or crossed.
	$(document).off("click.stripeKeyTest").on("click.stripeKeyTest", ".stripeKeyTest", function () {
		var button = $(this), mode = button.attr("data-mode"), result = $("#stripe" + mode + "TestResult");
		button.prop("disabled", true);
		result.html('<blockquote class="k-notification-info"><p>Asking Stripe...</p></blockquote>');
		jQuery.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Settings.cfc?method=testStripeKeys", dataType: "json", timeout: 60000,
			data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", mode: mode.toLowerCase(), publishableKey: $("#stripe" + mode + "PublishableKey").val(), secretKey: $("#stripe" + mode + "SecretKey").val() } })
			.done(function (response) {
				if (typeof response === "string") { try { response = JSON.parse(response); } catch (e) {} }
				var lines = (response && response.lines) || [{ ok: false, text: "The test could not run." }];
				var box = $("<blockquote></blockquote>").addClass(response && response.success ? "k-notification-success" : "k-notification-warning");
				if (response && response.success) { box.append($("<p></p>").append($("<b></b>").text("Success! Your " + mode.toLowerCase() + " keys work."))); }
				$.each(lines, function (i, line) { box.append($("<p></p>").text((line.note ? "ℹ " : line.ok ? "✓ " : "✗ ") + line.text)); });
				result.empty().append(box);
			})
			.fail(function (jqXHR) {
				if (jqXHR.status === 403) { createLoginWindow(); }
				result.empty().append($('<blockquote class="k-notification-error"></blockquote>').append($("<p></p>").text("The test could not run (" + (jqXHR.statusText || "no answer") + ").")));
			})
			.always(function () { button.prop("disabled", false); });
	});

		
		<!--- Numeric inputs --->
		$("#entriesPerBlogPage").kendoNumericTextBox({
			decimals: 0,
			format: "#",
			round: true
		});

		$("#videoMaxFileSizeMB").kendoNumericTextBox({
			decimals: 0,
			format: "#",
			round: true,
			min: 1
		});

		$("#heroCarouselImageCount").kendoNumericTextBox({
			decimals: 0,
			format: "#",
			round: true,
			min: 1,
			max: 10
		});

		<!--- The default-quality slider - matches cfimage's own 0.1-1.0 "quality" attribute range, shown as a
		percentage. tickPlacement none + the gradient track CSS below (see #defaultImageQuality .k-slider-track)
		is the "easy to see gradient" cue: red/small-file at the low end fading to green/high-quality at the high
		end, so the tradeoff reads at a glance without needing a live image preview. --->
		$("#defaultImageQuality").kendoSlider({
			min: 0.1,
			max: 1.0,
			smallStep: 0.05,
			largeStep: 0.1,
			tickPlacement: "none",
			showButtons: false,
			tooltip: {
				format: "{0:p0}"
			}
		});
		
		// !!! Note on the validators, all forms need a name attribute, otherwise the positioning of the messages will not work. --->
		$(document).ready(function() {

			var optionsValidator = $("#optionsForm").kendoValidator({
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
					<!--- The Kendo folder is only needed with the commercial Kendo UI (2026-10-17). Empty means the Kendo Core that
					comes with the blog (Application.cfc), so it no longer stops Blog Options being saved; with the commercial
					edition checked, an empty path would leave the site without Kendo. --->
					kendoFolderNeeded:
					function(input){
						if (input.is("[id='kendoFolderPath']") && $("#kendoCommercial").is(":checked") && !$.trim(input.val()).length) {
							input.attr("data-kendoFolderNeeded-msg", "Enter the Kendo folder path: the commercial Kendo UI edition is checked");
							return false;
						}
						return true;
					},
				}
			}).data("kendoValidator");

			<!--- Invoked when the submit button is clicked. Insted of using '$("form").submit(function(event) {' and 'event.preventDefault();', We are using direct binding here to speed up the event. --->
			var optionsSubmit = $('#optionsSubmit');
			optionsSubmit.on('click', function(e){ 
				
				e.preventDefault();         
				if (optionsValidator.validate()) {
					
					<!--- Open up a please wait dialog --->
					$.when(kendo.ui.ExtWaitDialog.show({ title: "Please wait...", message: "Please wait while we save the data.", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", icon: "k-ext-information" }));

					<!--- Send data to server --->
					setTimeout(function() {
						postOptions();
					}, 250);
					
				} else {

					<!--- 2026-10-14: a missing field is often inside a section that is closed, so nothing looked highlighted. Open
					each section that holds one, name the fields in the message, and go to the first. --->
					var invalidFields = $("#optionsForm").find(".k-invalid");
					var panelBar = $("#blogOptionsPanelBar").data("kendoPanelBar");
					var fieldNames = [];
					invalidFields.each(function(){
						var section = $(this).closest("#blogOptionsPanelBar > li");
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
		function postOptions(){

			jQuery.ajax({
				type: 'post', 
				url: '<cfoutput>#application.baseUrl#</cfoutput>/api/Settings.cfc?method=saveBlogOptions&csrfToken=<cfoutput>#csrfToken#</cfoutput>',
				<!--- Serialize the form. The csrfToken is in the form. --->
				data: $('#optionsForm').serialize(),
				dataType: "json",
				success: postOptionsResult, // calls the result function.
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

		function postOptionsResult(response){
			<!--- Close the wait window that was launched in the calling function. --->
			kendo.ui.ExtWaitDialog.hide();
			<!--- Payments (2026-10-14): nothing is saved when a payment setting is wrong (eg. a key pasted into the wrong box). --->
			if (response && response.paymentErrors && response.paymentErrors.length){
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Please check the payment settings", message: $("<div>").text(response.paymentErrors.join(" ")).html(), icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }));
				return;
			}
			<!--- Liked by (2026-12-07): its own call, so saveBlogOptions doesn't change; the window closes when it's done. --->
			var likeNames = $("#commentLikeNames");
			if (likeNames.length && likeNames.data("saved") !== likeNames.prop("checked")) {
				jQuery.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Comments.cfc?method=saveCommentLikeNames", dataType: "json",
					data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", on: likeNames.prop("checked") ? "1" : "0" } })
				.always(function() { $('#optionsWindow').kendoWindow('destroy'); });
				return;
			}
			<!--- Close this window. --->
			$('#optionsWindow').kendoWindow('destroy');
		}
	</script>
		
	<script>
		$(document).ready(function() {
			<!--- Create an accordian style panel for each blog options section. --->
			$("#blogOptionsPanelBar").kendoPanelBar({
				expandMode: "multiple"
			});
			<!--- Opened at a section (2026-10-16): createAdminInterfaceWindow(38, 'payments') expands that section and scrolls to it,
			so a "turn it on in Blog Options > Payments" link lands on the right spot. The key is the section's title without spaces. --->
			<cfif structKeyExists(URL, "optArgs") and reFind("^[A-Za-z]+$", URL.optArgs)>
			(function() {
				var wanted = <cfoutput>#serializeJson(lCase(URL.optArgs))#</cfoutput>;
				var section = $("#blogOptionsPanelBar > li").filter(function() {
					var title = $(this).children(".k-link, .k-panelbar-link, span").first().text();
					return $.trim(title).replace(/[^A-Za-z]/g, "").toLowerCase() === wanted;
				}).first();
				if (!section.length) { return; }
				$("#blogOptionsPanelBar").data("kendoPanelBar").expand(section, false);
				<!--- The window's content area is what scrolls. Opening the window puts it back at the top once more, so keep
				placing the section at the top for a couple of seconds while the window settles. --->
				var tries = 0;
				var place = setInterval(function() {
					var box = section.closest(".k-window-content");
					var offset = section.offset().top - box.offset().top;
					if (Math.abs(offset - 8) > 4) { box.scrollTop(box.scrollTop() + offset - 8); }
					if (++tries >= 10) { clearInterval(place); }
				}, 250);
				<!--- Stop as soon as the owner scrolls or clicks, so it never fights them. --->
				section.closest(".k-window-content").one("wheel touchstart mousedown keydown", function() { clearInterval(place); });
			})();
			</cfif>
			<!--- Payments: a searchable currency list (2026-10-14). --->
			$("#paymentCurrency").kendoDropDownList({ filter: "contains" });

		});//..document.ready
	</script>
		
	<form id="optionsForm" action="#" method="post" data-role="validator">
	<!---<input type="hidden" name="csrfToken" id="csrfToken" value="<cfoutput>#csrfToken#</cfoutput>">--->
	<input type="hidden" name="blogOptionId" id="blogOptionId" value="<cfoutput>#blogOptionId#</cfoutput>">
	<!--- The same side padding as the panel sections below, so every label column lines up. --->
	<div style="padding: 0 15px;">
	<table align="center" class="k-content adminBlocks" width="100%" cellpadding="2" cellspacing="0">
	  <cfsilent>
		<!---The first content class in the table should be empty. --->
		<cfset thisContentClass = HtmlUtilsObj.getKendoClass('')>
		<!--- Set the colspan property for borders --->
		<cfset thisColSpan = "2">
	  </cfsilent>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr valign="middle" height="30px">
		<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
			These Blog Options can be changed at any time. However, there may be required bits of data that are required, for example- such as obtaining and entering a Disqus key. There are a number of options here, but if you just want to get up and running as soon as possible we recommend:
			<ol>
				<li>Install a SSL certificate on your server and check the use SSL checkbox</li>
				<li>If you have a server re-write rule in place on the server to remove the index.cfm, check the server rewrite rule checkbox to make your links more concise</li>
				<li>Obtaining a Azure Maps API Key in order to embed maps into your posts</li>
				<li>Leaving the other default settings as they are unless you really want to use the Disqus commenting system or the Greensock animation library. </li>
			</ol>
		</td>
	  </tr>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	  <tr valign="middle" height="30px">
		<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
			If possible, you should always try to use SSL. However, this does require a certificate on the server and the site can be used without a SSL certificate. Be aware that your SEO score will suffer without SSL, and you may not be able to use any of the third party libraries that come with the blog, such as Bing maps or Disqus. Your security my also be impacted negatively.
		</td>
	  </tr>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr valign="middle" height="30px">
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width:<cfif session.isMobile>60<cfelse>20</cfif>%">Use SSL:</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>" style="width:<cfif session.isMobile>40<cfelse>80</cfif>%">
			<input type="checkbox" class="k-checkbox" id="useSsl" name="useSsl" value="1" <cfif useSsl>checked</cfif>>
		</td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Rewrite rule -->
	  <tr valign="middle" height="30px">
		<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
			A 'Server Rewrite Rule' essentially removes the index.cfm from all of your public pages and makes it easier for the search engines to digest the content in a SEO friendly way. The server re-write rules are placed on the server. You may have to get your server or hosting administrator involved to get it working on the server. If you have a server rewite rule on the server, and you're sure that it works, check the box below so that Galaxie Blog can generate the proper links. Be sure that your server side rewrite rules work before checking this box as you may not be able to get bck into this site unless you have direct access to the database to disable this setting once it is checked.
		</td>
	  </tr>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr valign="middle" height="30px">
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>">Server Rewrite Rule in place?</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input type="checkbox" class="k-checkbox" name="serverRewriteRuleInPlace" id="serverRewriteRuleInPlace" value="1" <cfif serverRewriteRuleInPlace>checked</cfif>>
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
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Defer scripts -->
	  <tr valign="middle" height="30px">
		<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
			Deferring the loading of non-essential scripts speeds up the loading of the site making the initial site to load faster. It is highly recommened to keep this setting unless you absolutely need all of the scripts to load before rendering the page.
		</td>
	  </tr>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr valign="middle" height="30px">
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>">Defer non-essential scripts?</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input type="checkbox" class="k-checkbox" name="deferScriptsAndCss" id="deferScriptsAndCss" value="1" <cfif deferScriptsAndCss>checked</cfif>>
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
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Minimize c-->
	  <tr valign="middle" height="30px">
		<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
			Galaxie Blog removes the comments and unneeded white space from the html, JavaScript and CSS of the page in order to load the page quicker (see /models/HtmlMinifier.cfc). This setting should be checked when you are in a production environment to improve page performance. You may want to turn this off if you are trying to debug code as the code is much easier to read when it is not compressed.
		</td>
	  </tr>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr valign="middle" height="30px">
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>">Minimize Code?</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input type="checkbox" class="k-checkbox" name="minimizeCode" id="minimizeCode" value="1" <cfif minimizeCode>checked</cfif>>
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
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Errors -->
	  <tr valign="middle" height="30px">
		<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
			To help us improve the blog, you can let your blog send the blog developer, Gregory Alexander, error related information. These errors only contain data related to the error and do not contain any personal information.
		</td>
	  </tr>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!--- 2026-10-03: mobile's narrow single-column width crammed the checkbox and this whole description into
	  one shared cell, which read as cluttered - moved the description to its own full-width row above the
	  checkbox instead, same "label row, then content row" stacking convention this file already uses elsewhere
	  (eg. noImageFallbackMode above). Desktop's wider two-column layout had room for both in one cell, so it's
	  unchanged. --->
	  <!--- The copy to Galaxie Blog's developer (2026-11-04, owner): off unless checked, saved with the error email settings
	  (saveBlogOptions developerCopy). Requests that look like bots probing for missing files never go to the developer. --->
	  <cfset developerCopyValue = application.blog.developerCopyOn()>
	  <cfset developerCopyHint = "Helps find bugs in Galaxie: the error, its address and the stack trace, never form values or visitors' details. Requests from bots looking for pages that don't exist are never sent. Off unless you check it.">
	  <cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">Send Diagnostics?</td>
	  </tr>
	  <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2" style="padding: 0px 12px 8px;">
			<span style="font-size:smaller">Email errors to the blog owner, as a nightly summary or right away (see Error emails below).</span>
		</td>
	  </tr>
	  <tr valign="middle" height="30px">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input type="checkbox" class="k-checkbox" name="sendDiagnostics" id="sendDiagnostics" value="1" <cfif application.SendDiagnostics>checked</cfif>>
		</td>
	  </tr>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2"><label for="developerCopy">Send a copy to Galaxie Blog's developer?</label></td>
	  </tr>
	  <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input type="checkbox" class="k-checkbox" name="developerCopy" id="developerCopy" value="1" <cfif developerCopyValue>checked</cfif>>
			<span class="k-form-hint"><cfoutput>#developerCopyHint#</cfoutput></span>
		</td>
	  </tr>
	  <cfelse><!---<cfif session.isMobile>--->
	  <tr valign="middle" height="30px">
		<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
			Email errors to the blog owner, as a nightly summary or right away (see Error emails below).
		</td>
	  </tr>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr valign="middle" height="30px">
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>">Send Diagnostics?</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input type="checkbox" class="k-checkbox" name="sendDiagnostics" id="sendDiagnostics" value="1" <cfif application.SendDiagnostics>checked</cfif>>
		</td>
	  </tr>
	  <tr valign="middle" height="30px">
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>"><label for="developerCopy">Send a copy to the developer?</label></td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input type="checkbox" class="k-checkbox" name="developerCopy" id="developerCopy" value="1" <cfif developerCopyValue>checked</cfif>>
			<span class="k-form-hint"><cfoutput>#developerCopyHint#</cfoutput></span>
		</td>
	  </tr>
	  </cfif>
	  <!--- Error emails (2026-10-18): one summary a night (the default) or an email for each new error - models/ErrorDigest.cfc.
	  Saved with the rest of Blog Options (saveBlogOptions, errorEmailMode/errorDigestHour). --->
	  <cfset errorDigest = application.blog.getErrorDigest()>
	  <cfset errorEmailModeValue = errorDigest.mode()>
	  <cfset errorDigestHourValue = errorDigest.digestHour()>
	  <cfsavecontent variable="errorEmailControls"><cfoutput>
		<select name="errorEmailMode" id="errorEmailMode">
			<option value="daily"<cfif errorEmailModeValue eq "daily"> selected</cfif>>A nightly summary (recommended)</option>
			<option value="immediate"<cfif errorEmailModeValue eq "immediate"> selected</cfif>>Right away, for each new error</option>
		</select>
		<div id="errorDigestHourWrapper" style="margin-top: 8px;<cfif errorEmailModeValue neq 'daily'> display: none;</cfif>">
			Send it after
			<select name="errorDigestHour" id="errorDigestHour">
				<cfloop from="0" to="23" index="errorHour">
					<option value="#errorHour#"<cfif errorHour eq errorDigestHourValue> selected</cfif>>#timeFormat(createTime(errorHour, 0, 0), "h tt")#</option>
				</cfloop>
			</select>
			<button type="button" class="k-button" id="sendErrorSummaryNow" style="margin-left: 8px;" title="Email the errors from the last 24 hours now">Send a summary now</button>
		</div>
		<script>
			$("##errorEmailMode").kendoDropDownList({
				change: function() { $("##errorDigestHourWrapper").toggle(this.value() === "daily"); }
			}).data("kendoDropDownList").wrapper.css("width", "#session.isMobile ? '95%' : '90%'#");
			$("##errorDigestHour").kendoDropDownList().data("kendoDropDownList").wrapper.css("width", "120px");
			$("##sendErrorSummaryNow").on("click", function() {
				var button = $(this).prop("disabled", true);
				$.ajax({
					type: "post",
					url: "#application.baseUrl#/api/Visitors.cfc?method=sendErrorSummaryNow",
					data: { csrfToken: "#csrfToken#" },
					dataType: "json"
				}).done(function(result) {
					var message = result.errors ? "Sent: " + result.errors + " error(s) in the last 24 hours." : "There were no errors in the last 24 hours, so nothing was sent.";
					if (result.errors && !result.sent) { message = result.errors + " error(s), but the email could not be sent: check the blog's email address in Blog Settings."; }
					kendo.ui.ExtAlertDialog.show({ title: "Error summary", message: message, icon: "k-ext-information", width: "#application.kendoExtendedUiWindowWidth#" });
				}).fail(function() {
					kendo.ui.ExtAlertDialog.show({ title: "Error summary", message: "The summary could not be sent.", icon: "k-ext-error", width: "#application.kendoExtendedUiWindowWidth#" });
				}).always(function() { button.prop("disabled", false); });
			});
		</script>
	  </cfoutput></cfsavecontent>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfif session.isMobile>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">Error emails:</td>
	  </tr>
	  <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2"><cfoutput>#errorEmailControls#</cfoutput></td>
	  </tr>
	  <cfelse>
	  <tr valign="middle">
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>"><label for="errorEmailMode">Error emails:</label></td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>" style="padding: 8px 40px 8px 12px;"><cfoutput>#errorEmailControls#</cfoutput></td>
	  </tr>
	  </cfif>
	  <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			The summary is one email with every error since the last one, the most frequent first and new ones marked, and nothing when there were no errors. If many errors happen at once (the site may be down), you still get one email right away. Times are in the blog's time zone.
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
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Caching -->
	  <tr valign="middle" height="30px">
		<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
			Galaxie Blog's caching features enhances performance and should <b>be enabled in production environments</b>. However, you will want to disable caching until you are <b>completely</b> finished setting up your site. This option should be checked when you need to immediately see your changes reflected on the front end after making site changes or writing new code. 
		</td>
	  </tr>
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <tr valign="middle" height="30px">
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>">Disable Cache?</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input type="checkbox" class="k-checkbox" name="disableCache" id="disableCache" value="1" <cfif disableCache>checked</cfif>>
		</td>
	  </tr>  
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  
	</table>
	</div>
	<br/>
		
	<!--- Section order (2026-10-15): set-up first (Kendo, media, email, payments), then optional services, retired ones last.
	2026-11-11 (owner): Say Hello and cfblogs.org first, so a blog that was updated rather than installed sees it; Admin Home next. --->
	<ul id="blogOptionsPanelBar">
	<!---//***********************************************************************************************
						Say hello (2026-11-04, owner)
	The Site Wizard's two opt-ins, for a blog that is already running: a blog that was updated, not installed, never saw the
	wizard's last screen. Not part of the form: Send sends at once (ProxyController.cfc sendHelloNow, Setup.cfc sendHello).
	//************************************************************************************************--->
	<cfset helloSentOn = application.events.getSetting(0, "helloSentOn", "")>
	<cfset cfblogsSentOn = application.events.getSetting(0, "cfblogsSentOn", "")>
	<li>
		Say Hello and cfblogs.org
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content adminBlocks" width="100%" cellpadding="2" cellspacing="0">
		  <cfsilent>
			<cfset thisContentClass = HtmlUtilsObj.getKendoClass('')>
			<cfset thisColSpan = "2">
		  </cfsilent>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <cfsilent><cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)></cfsilent>
		  <tr>
			<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
				<p>Let Galaxie Blog's author know your blog is running, and, if you like, have it added to cfblogs.org, the ColdFusion and Lucee blog aggregator, so your posts reach the CFML community. Nothing is sent until you press Send.</p>
			</td>
		  </tr>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
				<p><label><input type="checkbox" class="k-checkbox" id="optionsSayHello"> <b>Say hello</b>: let Galaxie Blog's author know this blog is running.</label><br>
				<span class="k-form-hint">Sends your site's name and address, the Galaxie version, ColdFusion or Lucee, and the database. It helps decide what to work on next. Nothing else is sent.</span></p>
				<p><label><input type="checkbox" class="k-checkbox" id="optionsAddToCfblogs"> <b>Add my blog to cfblogs.org</b></label><br>
				<span class="k-form-hint">Also sends your blog's feed address and the Blog Email Address from <a href="javascript:createAdminInterfaceWindow(39);">Blog Settings</a>, so the author can add it and let you know.</span></p>
				<p><button type="button" class="k-button" id="optionsSendHello" title="Send what you checked above to Galaxie Blog's author">Send</button></p>
				<p id="optionsHelloStatus"><cfoutput><cfif len(helloSentOn) and isDate(helloSentOn)>Sent on #dateFormat(helloSentOn, "mmmm d, yyyy")#<cfif len(cfblogsSentOn) and isDate(cfblogsSentOn)>, with the request to be added to cfblogs.org</cfif>.<cfelse>Not sent yet.</cfif></cfoutput></p>
			</td>
		  </tr>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		</table>
		<script>
			$("#optionsSendHello").on("click", function () {
				var button = $(this).prop("disabled", true);
				$.ajax({
					type: "post",
					url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Settings.cfc?method=sendHelloNow",
					data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", sayHello: $("#optionsSayHello").is(":checked"), addToCfblogs: $("#optionsAddToCfblogs").is(":checked") },
					dataType: "json"
				}).done(function (result) {
					if (typeof result === "string") { try { result = JSON.parse(result); } catch (e) { result = { message: result }; } }
					if (result.success) {
						$("#optionsHelloStatus").text("Sent on " + result.sentOn + ($("#optionsAddToCfblogs").is(":checked") ? ", with the request to be added to cfblogs.org." : "."));
					}
					kendo.ui.ExtAlertDialog.show({ title: "Say hello", message: result.message, icon: result.success ? "k-ext-information" : "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" });
				}).fail(function () {
					kendo.ui.ExtAlertDialog.show({ title: "Say hello", message: "It could not be sent. Please try again later.", icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" });
				}).always(function () { button.prop("disabled", false); });
			});
		</script>
	</div>
	</div>
	</li>

	<!---//***********************************************************************************************
						Admin Home (2026-11-11, owner 11-08)
	The three spots of the admin home's Up next row. Saved with the rest of Blog Options (saveBlogOptions, upNextPosted);
	read through AdminHome.cfc getUpNextOrder(). Blog-wide for now; per person would belong in My account.
	//************************************************************************************************--->
	<cfset upNextChoices = application.blog.getAdminHome().upNextChoices()>
	<cfset upNextOrder = application.blog.getAdminHome().getUpNextOrder()>
	<li>
		Admin Home
	<div class="k-content">
	<div style="padding: 15px;">
		<input type="hidden" name="upNextPosted" value="1">
		<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
		<table id="upNextTable" align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" style="table-layout: fixed">
		<colgroup><col style="width: 20%"><col></colgroup>
		<cfoutput>
		  <tr>
			<td colspan="2" class="#blockClass#">The Up next row at the top of the admin home has three cards. Choose what goes in each. A suggestion is the thing that needs you most right now, such as a comment to approve or a draft to finish. When there's nothing to suggest, or you hide it with its x, a card that isn't showing yet takes its place, so the row always has three.</td>
		  </tr>
		  <cfloop from="1" to="3" index="upNextSpot">
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="upNextCard#upNextSpot#">#listGetAt("First,Second,Third", upNextSpot)# card:</label></td>
			<td class="#blockClass#">
				<select id="upNextCard#upNextSpot#" name="upNextCard#upNextSpot#" class="upNextCard">
				<cfloop array="#upNextChoices#" index="upNextChoice">
					<option value="#upNextChoice.key#"<cfif upNextOrder[upNextSpot] eq upNextChoice.key> selected</cfif>>#encodeForHtml(upNextChoice.label)#</option>
				</cfloop>
				</select>
			</td>
		  </tr>
		  </cfloop>
		</cfoutput>
		</table>
		<script>
			$(".upNextCard").each(function () {
				$(this).kendoDropDownList().data("kendoDropDownList").wrapper.css("width", "<cfoutput>#session.isMobile ? '95%' : '60%'#</cfoutput>");
			});
		</script>
	</div>
	</div>
	</li>

	<!---//***********************************************************************************************
						Search Engines (2026-11-11, owner 11-09): IndexNow
	Saved with the rest of Blog Options (saveBlogOptions, indexNowPosted); see models/IndexNow.cfc.
	//************************************************************************************************--->
	<cfset indexNowObj = application.blog.getIndexNow()>
	<cfset indexNowOn = indexNowObj.isOn()>
	<cfset indexNowTestSite = indexNowObj.isTestSite()>
	<!--- Is Production unchecked in Blog Settings (2026-11-18): IndexNow stays off and the box can't be checked. --->
	<cfset indexNowNotProd = not indexNowObj.isProduction()>
	<cfset indexNowKeyUrl = "">
	<cfif indexNowOn>
		<cftry>
			<cfset indexNowKeyUrl = indexNowObj.keyFileUrl()>
			<cfcatch type="any"><cfset indexNowKeyUrl = ""></cfcatch>
		</cftry>
	</cfif>
	<li>
		Search Engines
	<div class="k-content">
	<div style="padding: 15px;">
		<input type="hidden" name="indexNowPosted" value="1">
		<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
		<table id="indexNowTable" align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" style="table-layout: fixed">
		<colgroup><col style="width: 20%"><col></colgroup>
		<cfoutput>
		  <tr>
			<td colspan="2" class="#blockClass#">When you release, change or take down a post or page, your blog can tell Bing and the other search engines that use IndexNow (Yandex, Seznam, Naver and more), so they look at it again within minutes instead of on their next visit. Google doesn't use IndexNow; it finds your changes through your sitemap.</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="indexNow">IndexNow:</label></td>
			<td class="#blockClass#"><span id="indexNowChoice"<cfif indexNowNotProd> style="cursor:not-allowed"</cfif>><input type="checkbox" class="k-checkbox" id="indexNow" name="indexNow" value="1"<cfif indexNowOn and not indexNowNotProd> checked</cfif><cfif indexNowNotProd> disabled style="pointer-events:none"</cfif>> <label for="indexNow"<cfif indexNowNotProd> style="pointer-events:none"</cfif>>Tell search engines when my posts and pages change</label></span>
				<cfif indexNowNotProd>
				<!--- The box is greyed out on a development site, so a click on it says why (2026-11-18). --->
				<script>
					$("##indexNowChoice").off("click").on("click", function () {
						kendo.ui.ExtAlertDialog.show({ title: "Turn on Is Production first", message: "This blog is set up as a development site, and a development site doesn't tell the search engines about its posts. To use IndexNow, check Is Production in Blog Settings, save, and then turn IndexNow on here.", icon: "k-ext-information", width: "#application.kendoExtendedUiWindowWidth#" });
					});
				</script>
				</cfif>
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">
				<cfif indexNowNotProd>
					This is set up as a development site (Is Production isn't checked in <a href="javascript:createAdminInterfaceWindow(39);">Blog Settings</a>), so IndexNow is off. Check Is Production there first, then turn IndexNow on here.
				<cfelseif indexNowTestSite>
					This blog's address (#encodeForHtml(application.blogHostUrl)#) can't be reached from the internet, so nothing is sent from here. It works once the blog is on its own domain.
				<cfelseif indexNowOn and len(indexNowKeyUrl)>
					Your blog proves the changes come from it with a key file, made for you: <a href="#encodeForHtmlAttribute(indexNowKeyUrl)#" target="_blank" rel="noopener">#encodeForHtml(indexNowKeyUrl)#</a>. Keep that file where it is. Each change sent is written to the galaxieIndexNow log.
				<cfelseif indexNowOn>
					The key file couldn't be written to your blog's folder, so nothing can be sent yet. Check that ColdFusion or Lucee may write files there.
				<cfelse>
					When you turn it on, your blog makes a small key file in its folder, which tells the search engines the changes really come from your blog.
				</cfif>
			</td>
		  </tr>
		  <!--- Posts in the feed (2026-11-19, owner): how many posts rss.cfm and atom.cfm send at a time. --->
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">Your <a href="#application.blogHostUrl#/rss.cfm" target="_blank" rel="noopener">RSS</a> and <a href="#application.blogHostUrl#/atom.cfm" target="_blank" rel="noopener">Atom</a> feeds send your newest posts, this many at a time (at most 50). Feed readers and other blogs can ask for older ones with <code>?page=2</code>, <code>?page=3</code> and so on.</td>
		  </tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="feedPostCount">Posts in the feed:</label></td>
			<td class="#blockClass#"><input type="number" id="feedPostCount" name="feedPostCount" min="1" max="50" step="1" value="#application.blog.getFeedPostCount()#" class="k-textbox" style="width: 90px;"></td>
		  </tr>
		</cfoutput>
		</table>
	</div>
	</div>
	</li>

	<li>
		Jquery Location and Kendo UI
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content adminBlocks" width="100%" cellpadding="2" cellspacing="0">
			
		  <cfsilent>
			<!---The first content class in the table should be empty. --->
			<cfset thisContentClass = HtmlUtilsObj.getKendoClass('')>
			<!--- Set the colspan property for borders --->
			<cfset thisColSpan = "2">
		  </cfsilent>
	
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
			  	It is generally recommended to use the google JQuery CDN. You should only change this if you want to change the JQuery version or if you want to host JQuery on your own server.
			  </td>
		  </tr>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="jQueryCDNPath">JQuery CDN Location:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input id="jQueryCDNPath" name="jQueryCDNPath" type="text" value="<cfoutput>#jQueryCDNPath#</cfoutput>" class="k-textbox" style="width: 95%" />    
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="jQueryCDNPath">JQuery CDN Location:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>"  style="width: 80%">
				<input id="jQueryCDNPath" name="jQueryCDNPath" type="text" value="<cfoutput>#jQueryCDNPath#</cfoutput>" class="k-textbox" style="width: 95%" />    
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
		  <tr valign="middle" height="30px">
			<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
				There are two Kendo UI libraries available: the open sourced version: and the Proffesional Edition which requires a license. This blog is fully functional using the open source free edition. Please check the box if you are using your own license for the commercial edition. If you change this setting, make sure to enter the path to the Kendo folder location that you're using below. 
			</td>
		  </tr>
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="kendoCommercial">Commercial Kendo UI Edition?</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="checkbox" class="k-checkbox" name="kendoCommercial" id="kendoCommercial" <cfif kendoCommercial>checked</cfif>>
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr valign="middle" height="30px">
			<td valign="bottom" align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width:20%">
				<label for="kendoCommercial">Commercial Kendo UI Edition?</label>
			</td>
			<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" style="width:80%">
				<input type="checkbox" class="k-checkbox" name="kendoCommercial" id="kendoCommercial" <cfif kendoCommercial>checked</cfif>>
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
		  <tr valign="middle" height="30px">
			<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
				Kendo UI Professional is a much larger download than Kendo Core. Since 5.0, public-facing pages always load Kendo Core, also when you are signed in, and a post that needs a Professional widget (e.g. it embeds a Kendo Grid) loads Professional by itself. The administrative pages use Kendo Professional. 
			</td>
		  </tr>
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="deferKendoCommercialOnPublicSite">Defer Kendo Commercial on Public Site?</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="checkbox" class="k-checkbox" name="deferKendoCommercialOnPublicSite" id="deferKendoCommercialOnPublicSite" checked disabled title="Always on since 5.0">
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr valign="middle" height="30px">
			<td valign="bottom" align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width:20%">
				<label for="deferKendoCommercialOnPublicSite">Defer Kendo Commercial on Public Site?</label>
			</td>
			<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" style="width:80%">
				<input type="checkbox" class="k-checkbox" name="deferKendoCommercialOnPublicSite" id="deferKendoCommercialOnPublicSite" checked disabled title="Always on since 5.0">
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
		  <tr valign="middle" height="30px">
			<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
				Only change this setting if you plan on moving the Kendo Core folder or if you use your own personal Kendo UI Professional license.<br/>
				It is the web address of the folder that holds Kendo's js and styles folders, from the site root, eg. /blog/assets/libs/kendo/2021R1/ (or /assets/libs/kendo/2021R1/ when the blog is at the site root).<br/>
				Note: the blog is tested with Kendo UI Professional 2021 R1 (2021.1.119). Use 2020 or later: earlier versions (eg. 2019) draw checkboxes and radio buttons differently, so the admin site shows plain ones.
			</td>
		  </tr>
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="kendoFolderPath">Kendo Folder Path:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="text" name="kendoFolderPath" id="kendoFolderPath" value="<cfoutput>#kendoFolderPath#</cfoutput>" class="k-textbox" style="width: 95%" />
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr valign="middle" height="30px">
			<td valign="bottom" align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width:20%">
				<label for="kendoFolderPath">Kendo Folder Path:</label>
			</td>
			<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" style="width:80%">
				<input type="text" name="kendoFolderPath" id="kendoFolderPath" value="<cfoutput>#kendoFolderPath#</cfoutput>" class="k-textbox" style="width: 50%" />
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
	<!---//***********************************************************************************************
						Media Uploads
	//************************************************************************************************--->
	<li>
		Media Uploads
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content adminBlocks" width="100%" cellpadding="2" cellspacing="0">
		  <cfsilent>
			<!---The first content class in the table should be empty. --->
			<cfset thisContentClass = HtmlUtilsObj.getKendoClass('')>
			<!--- Set the colspan property for borders --->
			<cfset thisColSpan = "2">
		  </cfsilent>

		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <cfsilent>
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  </cfsilent>
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
				<p>Sets the site-wide defaults for image and video uploads. The image quality slider pre-fills the same slider shown on each upload - admins can still nudge it per image, but this is where it starts. Pictures in posts are made smaller as you upload them, and your readers get a small WebP copy. GIFs, and pictures uploaded at 100%, stay as they are. The video size limit rejects an enclosure video upload outright once it crosses this size, before it ever reaches the site's videos folder.</p>
			</td>
		  </tr>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="defaultImageQuality">Default Image Quality:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2" style="padding: 8px 12px;">
				<input id="defaultImageQuality" name="defaultImageQuality" value="<cfoutput>#defaultImageQuality#</cfoutput>" /><div class="k-form-hint">Left = smaller files, right = sharper images.</div>
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
		  	<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">Left = smaller files, right = sharper images.</td>
		  </tr>
		  <tr height="2px">
		  	<td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
				<label for="defaultImageQuality">Default Image Quality:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" style="padding: 8px 40px 8px 12px;">
				<input id="defaultImageQuality" name="defaultImageQuality" value="<cfoutput>#defaultImageQuality#</cfoutput>" />
			</td>
		  </tr>
		</cfif>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfsilent>
		<cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		</cfsilent>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="videoMaxFileSizeMB">Max Video Upload Size (MB):</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input id="videoMaxFileSizeMB" name="videoMaxFileSizeMB" value="<cfoutput>#videoMaxFileSizeMB#</cfoutput>" />
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
				<label for="videoMaxFileSizeMB">Max Video Upload Size (MB):</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input id="videoMaxFileSizeMB" name="videoMaxFileSizeMB" value="<cfoutput>#videoMaxFileSizeMB#</cfoutput>" />
			</td>
		  </tr>
		</cfif>
		  <!-- Border -->
		  <tr height="2px">
			<td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfsilent>
		<cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		</cfsilent>
		  		  <!--- Popular Blogs (2026-10-31, owner): the home page's Popular Blogs strip waits until the blog has this many posts, so a new
		  blog does not show the same few posts twice. Saved as a setting (saveBlogOptions, blog.cfc getPopularPostsMinPosts). --->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
				<h4 class="adminBlockHeading">Popular Blogs</h4>
				<p>The home page shows a strip of your most-read posts once the blog has enough posts. Until then it would only repeat the same few posts shown below it. Set how many blog posts that takes; 0 shows it always.</p>
				<label for="popularPostsMinPosts">Show Popular Blogs once the blog has</label>
				<input type="number" class="k-textbox" id="popularPostsMinPosts" name="popularPostsMinPosts" min="0" max="1000" step="1" style="width: 90px;" value="<cfoutput>#application.blog.posts.getPopularPostsMinPosts()#</cfoutput>"> posts
				<div class="k-form-hint">Your blog has <cfoutput>#application.blog.posts.getBlogPostCount()#</cfoutput> blog posts now.</div>
			</td>
		  </tr>
<tr height="2px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
				<h4 class="adminBlockHeading">No-Image Fallback</h4>
			</td>
		  </tr>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
				<p>What shows in place of a post's missing image, for posts with no enclosure at all. "Generic" keeps today's plain placeholder image. "Generated CSS Gradients" shows a unique color-gradient banner per post - a deterministic gradient built from the post itself, not an AI-generated image, and nothing to upload or manage. "Pool Photo" shows either a single photo or a small carousel (see Pool Display below) drawn from a shared pool you upload once (Manage Hero Image Pool, elsewhere in the admin) - which image(s) a post gets is picked deterministically from the post's own ID, not randomly, so the same post always shows the same picture(s) instead of reshuffling on every visit. Pool Image Count controls how many images the carousel shows per post. "None" removes the image area entirely, for a text-only look. Pool falls back to Generated CSS Gradients automatically until that pool has at least one image in it.</p>
			</td>
		  </tr>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="noImageFallbackMode">No-Image Fallback:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2" style="padding: 8px 12px;">
				<script>
					<!--- Kendo's own width init option silently ignores a percentage in this version - it falls
					back to its default calculated size (confirmed live at 206x40) instead of resolving against the
					cell. Setting the rendered wrapper's CSS width directly after init, instead of through Kendo's
					own option, is the standard workaround and isn't subject to that bug. --->
					$("#noImageFallbackMode").kendoDropDownList({
						change: function() {
							$("#manageHeroImagePoolWrapper").toggle(this.value() === "pool");
							$("#configureAnimationDefaultsWrapper").toggle(this.value() === "animation");
								$(".poolDisplayModeRow, .poolImageCountRow").toggle(this.value() === "pool");
								$(".fallbackArtRow").toggle(this.value() === "generated" || this.value() === "pool");
						}
					}).data("kendoDropDownList").wrapper.css("width", "95%");
				</script>
				<select name="noImageFallbackMode" id="noImageFallbackMode">
					<option value="generic" <cfif noImageFallbackMode eq "generic">selected</cfif>>Generic (today's placeholder image)</option>
					<option value="generated" <cfif noImageFallbackMode eq "generated">selected</cfif>>Generated CSS Gradients (no AI)</option>
					<option value="pool" <cfif noImageFallbackMode eq "pool">selected</cfif>>Pool Photo (same each time, not random)</option>
					<option value="animation" <cfif noImageFallbackMode eq "animation">selected</cfif>>Animated Background (single-post pages only)</option>
					<option value="none" <cfif noImageFallbackMode eq "none">selected</cfif>>None (no image area)</option>
				</select>
				<!--- Only meaningful once No-Image Fallback is actually set to Pool - shown/hidden by the dropdown's
				own change handler above, matching its initial state here so there's no flash of the wrong state on load. --->
				<div id="manageHeroImagePoolWrapper" style="margin-top: 8px;<cfif noImageFallbackMode neq 'pool'> display: none;</cfif>">
					<button type="button" class="k-button k-primary" onclick="createAdminInterfaceWindow(73)" ontouchend="createAdminInterfaceWindow(73)" title="Pick the photos used for posts without a picture">Manage Hero Image Pool</button>
				</div>
				<!--- Same shown-once-relevant pattern as the pool button above, just for 'animation'. Sets
				window.currentEnclosureEntityType='blogOption' right before opening window 79 so
				heroAnimationEditor.cfm/saveBlogOptionAnimation save the SITE-WIDE default (BlogOption.AnimationEffect/AnimationOptions),
				not a per-post override - see heroAnimationEditor.cfm's own file-header comment on the two contexts. --->
				<div id="configureAnimationDefaultsWrapper" style="margin-top: 8px;<cfif noImageFallbackMode neq 'animation'> display: none;</cfif>">
					<button type="button" class="k-button k-primary" onclick="window.currentEnclosureEntityType='blogOption';createAdminInterfaceWindow(79,<cfoutput>#blogOptionId#</cfoutput>);" ontouchend="window.currentEnclosureEntityType='blogOption';createAdminInterfaceWindow(79,<cfoutput>#blogOptionId#</cfoutput>);" title="Set the moving background for posts without a picture">Configure Animation Defaults</button>
				</div>
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
				<label for="noImageFallbackMode">No-Image Fallback:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" style="padding: 8px 40px 8px 12px;">
				<script>
					<!--- Kendo's own width init option silently ignores a percentage in this version - it falls
					back to its default calculated size (confirmed live at 206x40) instead of resolving against the
					cell. Setting the rendered wrapper's CSS width directly after init, instead of through Kendo's
					own option, is the standard workaround and isn't subject to that bug. --->
					$("#noImageFallbackMode").kendoDropDownList({
						change: function() {
							$("#manageHeroImagePoolWrapper").toggle(this.value() === "pool");
							$("#configureAnimationDefaultsWrapper").toggle(this.value() === "animation");
								$(".poolDisplayModeRow, .poolImageCountRow").toggle(this.value() === "pool");
								$(".fallbackArtRow").toggle(this.value() === "generated" || this.value() === "pool");
						}
					}).data("kendoDropDownList").wrapper.css("width", "60%");
				</script>
				<select name="noImageFallbackMode" id="noImageFallbackMode">
					<option value="generic" <cfif noImageFallbackMode eq "generic">selected</cfif>>Generic (today's placeholder image)</option>
					<option value="generated" <cfif noImageFallbackMode eq "generated">selected</cfif>>Generated CSS Gradients (no AI)</option>
					<option value="pool" <cfif noImageFallbackMode eq "pool">selected</cfif>>Pool Photo (same each time, not random)</option>
					<option value="animation" <cfif noImageFallbackMode eq "animation">selected</cfif>>Animated Background (single-post pages only)</option>
					<option value="none" <cfif noImageFallbackMode eq "none">selected</cfif>>None (no image area)</option>
				</select>
				<!--- Only meaningful once No-Image Fallback is actually set to Pool - shown/hidden by the dropdown's
				own change handler above, matching its initial state here so there's no flash of the wrong state on load. --->
				<div id="manageHeroImagePoolWrapper" style="margin-top: 8px;<cfif noImageFallbackMode neq 'pool'> display: none;</cfif>">
					<button type="button" class="k-button k-primary" onclick="createAdminInterfaceWindow(73)" ontouchend="createAdminInterfaceWindow(73)" title="Pick the photos used for posts without a picture">Manage Hero Image Pool</button>
				</div>
				<!--- Same shown-once-relevant pattern as the pool button above, just for 'animation'. Sets
				window.currentEnclosureEntityType='blogOption' right before opening window 79 so
				heroAnimationEditor.cfm/saveBlogOptionAnimation save the SITE-WIDE default (BlogOption.AnimationEffect/AnimationOptions),
				not a per-post override - see heroAnimationEditor.cfm's own file-header comment on the two contexts. --->
				<div id="configureAnimationDefaultsWrapper" style="margin-top: 8px;<cfif noImageFallbackMode neq 'animation'> display: none;</cfif>">
					<button type="button" class="k-button k-primary" onclick="window.currentEnclosureEntityType='blogOption';createAdminInterfaceWindow(79,<cfoutput>#blogOptionId#</cfoutput>);" ontouchend="window.currentEnclosureEntityType='blogOption';createAdminInterfaceWindow(79,<cfoutput>#blogOptionId#</cfoutput>);" title="Set the moving background for posts without a picture">Configure Animation Defaults</button>
				</div>
			</td>
		  </tr>
		</cfif>
		<!--- The generated pictures (11-03, owner): their shapes, and a motion on the post's own page. Shown for Generated, and for Pool,
		which uses them until the pool has pictures. Buttons that work as one choice each; the hidden fields go with the form. --->
		  <tr class="fallbackArtRow"<cfif not listFind("generated,pool", noImageFallbackMode)> style="display: none;"</cfif>>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
				<label>Generated pictures:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" style="padding: 8px 12px;">
				<input type="hidden" name="fallbackArtPosted" value="1">
				<input type="hidden" name="fallbackArtShapes" id="fallbackArtShapes" value="<cfoutput>#encodeForHtmlAttribute(fallbackArtShapes)#</cfoutput>">
				<input type="hidden" name="fallbackArtMotion" id="fallbackArtMotion" value="<cfoutput>#encodeForHtmlAttribute(fallbackArtMotion)#</cfoutput>">
				<input type="hidden" name="fallbackArtSpeed" id="fallbackArtSpeed" value="<cfoutput>#encodeForHtmlAttribute(fallbackArtSpeed)#</cfoutput>">
				<div class="fallbackArtChoices" data-field="fallbackArtShapes" role="radiogroup" aria-label="Shapes">
					<button type="button" class="k-button normalFontWeight" data-value="straight"><i class="fontAwesomeIcon fas fa-grip-lines-vertical"></i>Straight</button>
					<button type="button" class="k-button normalFontWeight" data-value="mixed"><i class="fontAwesomeIcon fas fa-shapes"></i>Mixed: straight, round and two glows</button>
				</div>
				<div class="k-form-hint" style="display: block;">Each post keeps its own colors and shape. Mixed changes the picture of some posts that use one now.</div>
				<div class="fallbackArtChoices" data-field="fallbackArtMotion" role="radiogroup" aria-label="Motion" style="margin-top: 8px;">
					<button type="button" class="k-button normalFontWeight" data-value=""><i class="fontAwesomeIcon fas fa-pause"></i>Still</button>
					<button type="button" class="k-button normalFontWeight" data-value="drift" title="The colors slowly wander"><i class="fontAwesomeIcon fas fa-wind"></i>Slow drift</button>
					<button type="button" class="k-button normalFontWeight" data-value="shift" title="The colors slowly change"><i class="fontAwesomeIcon fas fa-palette"></i>Color shift</button>
					<button type="button" class="k-button normalFontWeight" data-value="breathe" title="The picture gently grows and shrinks"><i class="fontAwesomeIcon fas fa-lungs"></i>Breathe</button>
				</div>
				<div class="fallbackArtChoices" id="fallbackArtSpeedRow" data-field="fallbackArtSpeed" role="radiogroup" aria-label="Speed" style="margin-top: 6px;<cfif not len(fallbackArtMotion)> display: none;</cfif>">
					<button type="button" class="k-button normalFontWeight" data-value="slow"><i class="fontAwesomeIcon fas fa-feather"></i>Slow</button>
					<button type="button" class="k-button normalFontWeight" data-value=""><i class="fontAwesomeIcon fas fa-gauge"></i>Normal</button>
					<button type="button" class="k-button normalFontWeight" data-value="fast"><i class="fontAwesomeIcon fas fa-bolt"></i>Lively</button>
				</div>
				<div class="k-form-hint" style="display: block;">Moves on the post's own page only. The cards stay still, and so does the post for visitors who asked their device for less motion.</div>
				<style>
					.fallbackArtChoices { display: flex; flex-wrap: wrap; gap: 4px; }
					<!--- Every icon the same width; Kendo buttons are flex boxes, which drop the space before the word. --->
					.fallbackArtChoices .fontAwesomeIcon { width: 1.25em; text-align: center; margin-right: 4px; }
				</style>
				<script>
					$(".fallbackArtChoices").each(function () {
						var box = $(this), field = $("#" + box.data("field"));
						var mark = function () { box.find("button").each(function () { var on = String($(this).data("value")) === field.val(); $(this).toggleClass("k-primary", on).attr("aria-checked", on ? "true" : "false"); }); };
						box.on("click", "button", function () {
							field.val(String($(this).data("value")));
							mark();
							if (box.data("field") === "fallbackArtMotion") { $("#fallbackArtSpeedRow").toggle(!!field.val()); }
						});
						mark();
					});
				</script>
			</td>
		  </tr>

		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfsilent>
		<cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		</cfsilent>
		  <tr height="2px" class="poolDisplayModeRow" <cfif noImageFallbackMode neq 'pool'>style="display:none;"</cfif>>
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<!--- 2026-10-03: only meaningful when noImageFallbackMode is actually 'pool' - shown/hidden by that
		dropdown's own change handler above, matching its initial state here so there's no flash of the wrong
		state on load (same shown-once-relevant pattern as manageHeroImagePoolWrapper/
		configureAnimationDefaultsWrapper, just applied to whole table rows instead of a div). --->
		<cfif session.isMobile>
		  <tr valign="middle" class="poolDisplayModeRow" <cfif noImageFallbackMode neq 'pool'>style="display:none;"</cfif>>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="heroPoolDisplayMode">Pool Display:</label>
			</td>
		   </tr>
		   <tr class="poolDisplayModeRow" <cfif noImageFallbackMode neq 'pool'>style="display:none;"</cfif>>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2" style="padding: 8px 12px;">
				<script>
					<!--- See noImageFallbackMode's own comment above - Kendo's width init option ignores a
					percentage here, so the wrapper's CSS width is set directly after init instead. --->
					$("#heroPoolDisplayMode").kendoDropDownList({}).data("kendoDropDownList").wrapper.css("width", "95%");
				</script>
				<select name="heroPoolDisplayMode" id="heroPoolDisplayMode">
					<option value="carousel" <cfif heroPoolDisplayMode eq "carousel">selected</cfif>>Carousel (rotates through Pool Image Count images)</option>
					<option value="single" <cfif heroPoolDisplayMode eq "single">selected</cfif>>Single Image (one photo, no carousel widget)</option>
				</select>
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr class="poolDisplayModeRow" <cfif noImageFallbackMode neq 'pool'>style="display:none;"</cfif>>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
				<label for="heroPoolDisplayMode">Pool Display:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" style="padding: 8px 40px 8px 12px;">
				<script>
					<!--- See noImageFallbackMode's own comment above - Kendo's width init option ignores a
					percentage here, so the wrapper's CSS width is set directly after init instead. --->
					$("#heroPoolDisplayMode").kendoDropDownList({}).data("kendoDropDownList").wrapper.css("width", "60%");
				</script>
				<select name="heroPoolDisplayMode" id="heroPoolDisplayMode">
					<option value="carousel" <cfif heroPoolDisplayMode eq "carousel">selected</cfif>>Carousel (rotates through Pool Image Count images)</option>
					<option value="single" <cfif heroPoolDisplayMode eq "single">selected</cfif>>Single Image (one photo, no carousel widget)</option>
				</select>
			</td>
		  </tr>
		</cfif>
		  <!-- Border -->
		  <tr height="2px" class="poolDisplayModeRow" <cfif noImageFallbackMode neq 'pool'>style="display:none;"</cfif>>
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfsilent>
		<cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		</cfsilent>
		  <tr height="2px" class="poolImageCountRow" <cfif noImageFallbackMode neq 'pool'>style="display:none;"</cfif>>
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle" class="poolImageCountRow" <cfif noImageFallbackMode neq 'pool'>style="display:none;"</cfif>>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="heroCarouselImageCount">Pool Image Count:</label>
			</td>
		   </tr>
		   <tr class="poolImageCountRow" <cfif noImageFallbackMode neq 'pool'>style="display:none;"</cfif>>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input id="heroCarouselImageCount" name="heroCarouselImageCount" value="<cfoutput>#heroCarouselImageCount#</cfoutput>" /><div class="k-form-hint">How many pool pictures each post shows.</div>
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr class="poolImageCountRow" <cfif noImageFallbackMode neq 'pool'>style="display:none;"</cfif>>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
				<label for="heroCarouselImageCount">Pool Image Count:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input id="heroCarouselImageCount" name="heroCarouselImageCount" value="<cfoutput>#heroCarouselImageCount#</cfoutput>" /><div class="k-form-hint">How many pool pictures each post shows.</div>
			</td>
		  </tr>
		</cfif>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfsilent>
		<cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		</cfsilent>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<!--- 5.0 (2026-10-19): Post Hero Style - how a post's image, gradient or animated hero shows on its own page. A post can
		pick its own in its Hero text window. --->
		  <tr>
			<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
				<p>How a post's picture, gradient or animated hero shows on the post's own page. Point at a card to see it move. Any post can choose its own style in its Hero text window. Carousels, maps and videos show as they are in every style.</p>
			</td>
		  </tr>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<!--- Picture cards instead of a dropdown (owner, 10-23): each plays a short scroll of its style (heroStyleCards.cfm). --->
		  <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2" style="padding: 8px 12px;">
				<cfset heroCardsId = "postHeroStyle">
				<cfset heroCardsName = "postHeroStyle">
				<cfset heroCardsValue = postHeroStyle>
				<cfset heroCardsBlogChoice = "">
				<cfset heroCardsSmall = false>
				<cfinclude template="heroStyleCards.cfm">
			</td>
		  </tr>
		  <!-- Border -->
		  <tr height="2px">
			<td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		</table>
	</div>
	</div>
	</li>

	<!---//***********************************************************************************************
						Subscriber Email (2026-10-12)
	//************************************************************************************************--->
	<li>
		Subscriber Email
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content adminBlocks" width="100%" cellpadding="2" cellspacing="0">
		  <cfsilent>
			<!---The first content class in the table should be empty. --->
			<cfset thisContentClass = HtmlUtilsObj.getKendoClass('')>
			<!--- Set the colspan property for borders --->
			<cfset thisColSpan = "2">
		  </cfsilent>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
				<p>Choose what happens when you save a blog post with Released checked. A post scheduled for a later date is always emailed to your subscribers when it goes live, whatever you choose here. Pages are never emailed.</p>
			</td>
		  </tr>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">When a post is released:</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<label><input type="radio" class="k-radio" name="releasedPostEmailMode" value="prompt" <cfif releasedPostEmailMode neq "auto">checked</cfif>> Ask me each time I save a released post</label><br/>
				<label><input type="radio" class="k-radio" name="releasedPostEmailMode" value="auto" <cfif releasedPostEmailMode eq "auto">checked</cfif>> Email my subscribers automatically the first time a post is released</label>
			</td>
		  </tr>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		</table>
	</div>
	</div>
	</li>
	<!--- Payments (2026-10-14): the currency, tax, test or live mode, and the owner's own Stripe keys - see models/Payments.cfc.
	Saved with the rest of Blog Options (saveBlogOptions; moved here from Blog Settings at the owner's request). The secret fields are always empty here: a saved secret is never
	sent to the browser, only that it is saved and its last 4 characters, and a blank field keeps it. --->
	<li>
		Payments
	<div class="k-content">
	<div style="padding: 15px;">
		<input type="hidden" name="paymentSettingsPosted" value="1">
		<!--- The admin block look is in blogContentCss.cfm (table.adminBlocks). The panel bar style at the top of this page clears
		borders and padding inside Blog Options by id, so the block rules need the id here. --->
		<style>
			#blogOptionsPanelBar table.adminBlocks td { padding: 5px 10px !important; }
			#blogOptionsPanelBar table.adminBlocks > tbody > tr > td[align="right"]:not([colspan]) { padding-right: 7px !important; }
			#blogOptionsPanelBar table.adminBlocks tr.blockSpacer td { padding: 0 !important; }
			<!--- The older sections' spacer rows (<tr height="2px"> with an empty cell) stay thin too. --->
			#blogOptionsPanelBar table.adminBlocks > tbody > tr[height] > td:empty, #blogOptionsPanelBar table.adminBlocks td.border:empty { padding: 0 !important; height: 4px; }
			<!--- A grey that shows on light and dark themes alike (owner, 10-16: #ddd was too faint). --->
			#blogOptionsPanelBar table.adminBlocks td.border { border-top: 1px solid rgba(128,128,128,0.45) !important; }
		</style>
		<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
		<table id="paymentSettingsTable" align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" style="table-layout: fixed">
		<colgroup><col style="width: 20%"><col></colgroup>
		<cfoutput>
		  <tr>
			<td class="#blockClass#" colspan="2">
				Take payment for bookings through your own Stripe account. The money goes straight to your account; Galaxie Blog takes no cut, and only Stripe's normal fees apply. Visitors pay on Stripe's own checkout page, so card details never reach your server.
			</td>
		  </tr>
		<cfif paymentSettings.secretsUnreadable>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" colspan="2"><b>Your saved Stripe secrets can't be read any more</b> (galaxie.ini.cfm, which holds the key they were saved with, was replaced). Enter them again below.</td>
		  </tr>
		</cfif>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr><td colspan="2" class="#blockClass#">Every price on the blog is in this currency.</td></tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="paymentCurrency">Currency:</label></td>
			<td class="#blockClass#">
				<select id="paymentCurrency" name="paymentCurrency" style="width: #session.isMobile ? '95%' : '50%'#">
				<cfloop array="#paymentCurrencies#" index="thisCurrency">
					<option value="#thisCurrency.code#"<cfif thisCurrency.code eq paymentSettings.currency> selected</cfif>>#encodeForHtml(thisCurrency.name)#</option>
				</cfloop>
				</select>				
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr><td colspan="2" class="#blockClass#">Whether your sessions or events are taxable depends on where you and your clients are; check with your accountant.</td></tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right" valign="top">Tax:</td>
			<td class="#blockClass#">
				<label><input type="radio" class="k-radio" name="paymentTaxMode" value="included"<cfif paymentSettings.taxMode neq "add"> checked</cfif>> Prices include tax</label><br>
				<label><input type="radio" class="k-radio" name="paymentTaxMode" value="add"<cfif paymentSettings.taxMode eq "add"> checked</cfif>> Add tax at checkout:</label>
				<input type="text" id="paymentTaxName" name="paymentTaxName" value="#encodeForHtmlAttribute(paymentSettings.taxName)#" maxlength="50" placeholder="Sales tax" class="k-textbox" style="width: 200px;" aria-label="Tax name">
				<input type="number" id="paymentTaxRate" name="paymentTaxRate" value="#paymentSettings.taxRate gt 0 ? paymentSettings.taxRate : ''#" min="0" max="99.999" step="0.001" placeholder="8.25" class="k-textbox" style="width: 90px;" aria-label="Tax rate in percent"> %
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr><td colspan="2" class="#blockClass#">While test mode is checked, the test keys are used and no real money moves: pay with Stripe's test card 4242 4242 4242 4242, any future date and any 3 digits. Uncheck it when you're ready to take real payments.</td></tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr><td colspan="2" class="#blockClass#"><cfif paymentStatus.ready>Ready to take #paymentStatus.testMode ? 'test' : 'real'# payments.<cfelse>Still needed for #paymentStatus.testMode ? 'test' : 'real'# payments: #encodeForHtml(arrayToList(paymentStatus.missing, ', '))#.</cfif></td></tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right" valign="top"><label for="paymentTestMode">Test mode:</label></td>
			<td class="#blockClass#">
				<input type="checkbox" class="k-checkbox" id="paymentTestMode" name="paymentTestMode" value="1"<cfif paymentSettings.testMode> checked</cfif>>				
			</td>
		  </tr>
		</cfoutput>
		<!--- The same three keys for each mode. --->
		<cfloop list="Test,Live" index="paymentMode">
			<cfset modeKeys = paymentMode eq "Test" ? paymentSettings.test : paymentSettings.live>
			<cfset modePrefix = paymentMode eq "Test" ? "test" : "live">
		<cfoutput>
		  <tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Stripe #lCase(paymentMode)# keys</h4></td></tr>
		<cfif paymentMode eq "Test">
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" colspan="2">In your Stripe dashboard, under Developers &gt; API keys, with "Test mode" switched on. The test and live keys are separate, so you can try everything with the test keys first.</td>
		  </tr>
		</cfif>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="stripe#paymentMode#PublishableKey">Publishable key:</label></td>
			<td class="#blockClass#"><!--- A textarea: the key is about 107 characters and would be cut off in a one-line box. ---><textarea id="stripe#paymentMode#PublishableKey" name="stripe#paymentMode#PublishableKey" rows="3" placeholder="pk_#modePrefix#_..." autocomplete="off" spellcheck="false" class="k-textbox" style="width: 95%; resize: none; word-break: break-all;">#encodeForHtml(modeKeys.publishableKey)#</textarea></td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="stripe#paymentMode#SecretKey">Secret key:</label></td>
			<td class="#blockClass#">
				<input type="password" id="stripe#paymentMode#SecretKey" name="stripe#paymentMode#SecretKey" value="" placeholder="<cfif modeKeys.hasSecretKey and len(modeKeys.secretKeyHint)>Saved, #modeKeys.secretKeyHint# - leave blank to keep it<cfelse>sk_#modePrefix#_...</cfif>" autocomplete="new-password" spellcheck="false" class="k-textbox" style="width: 95%">
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="stripe#paymentMode#WebhookSecret">Webhook signing secret:</label></td>
			<td class="#blockClass#">
				<input type="password" id="stripe#paymentMode#WebhookSecret" name="stripe#paymentMode#WebhookSecret" value="" placeholder="<cfif modeKeys.hasWebhookSecret and len(modeKeys.webhookSecretHint)>Saved, #modeKeys.webhookSecretHint# - leave blank to keep it<cfelse>whsec_...</cfif>" autocomplete="new-password" spellcheck="false" class="k-textbox" style="width: 95%">
			</td>
		  </tr>
		  <!--- Test button (2026-10-23, owner): asks Stripe about the keys typed above, before they are saved (Payments.cfc testKeys). --->
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"></td>
			<td class="#blockClass#">
				<button type="button" class="k-button stripeKeyTest" data-mode="#paymentMode#" title="Ask Stripe whether the keys and webhook above work">Test the #lCase(paymentMode)# keys</button> <span class="k-form-hint">Checks the keys and the webhook with Stripe. Nothing is changed.</span>
				<div id="stripe#paymentMode#TestResult"></div>
			</td>
		  </tr>
		<cfif len(modeKeys.publishableKey) or modeKeys.hasSecretKey or modeKeys.hasWebhookSecret>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"></td>
			<td class="#blockClass#"><label><input type="checkbox" class="k-checkbox" name="clear#paymentMode#Keys" value="1"> Remove the saved #lCase(paymentMode)# keys</label></td>
		  </tr>
		</cfif>
		</cfoutput>
		</cfloop>
		<cfoutput>
		  <tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Webhook</h4></td></tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">Stripe tells the blog when a payment goes through by sending a signed message to the address below; a booking is only confirmed as paid when one arrives. In your Stripe dashboard, search for <b>webhooks</b> and click <b>+ Add destination</b>. Check the events checkout.session.completed, checkout.session.async_payment_succeeded, checkout.session.expired and charge.refunded (search for each one) and click Continue, choose <b>Webhook endpoint</b>, and paste this address as the Endpoint URL. On the new destination's page, click <b>Reveal</b> under Signing secret and paste the secret (whsec_...) above. Test and live mode each need their own destination.</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr><td colspan="2" class="#blockClass#">Click it to select it for copying.</td></tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="paymentWebhookUrl">Webhook address:</label></td>
			<td class="#blockClass#"><textarea id="paymentWebhookUrl" rows="2" readonly class="k-textbox" style="width: 95%; resize: none; word-break: break-all;" onclick="this.select();">#encodeForHtml(paymentSettings.webhookUrl)#</textarea></td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">Testing on your own computer? Stripe can't reach it, so use the Stripe CLI instead. This command prints the signing secret to use for testing:<br><code style="word-break: break-all; white-space: normal;">stripe listen --forward-to #encodeForHtml(paymentSettings.webhookUrl)#</code></td>
		  </tr>
		</cfoutput>
		</table>
	</div>
	</div>
	</li>
			
	<!---//***********************************************************************************************
						Member Accounts
	//************************************************************************************************--->
	<!--- Member accounts (2026-10-15): visitors sign in with a one-time emailed link, no passwords - see models/Members.cfc.
	Saved with the rest of Blog Options (saveBlogOptions, memberSettingsPosted). --->
	<li>
		Member Accounts
	<div class="k-content">
	<div style="padding: 15px;">
		<input type="hidden" name="memberSettingsPosted" value="1">
		<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
		<table id="memberSettingsTable" align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" style="table-layout: fixed">
		<colgroup><col style="width: 20%"><col></colgroup>
		<cfoutput>
		  <tr>
			<td colspan="2" class="#blockClass#">Let visitors sign in to see their bookings and sign-ups in one place, and have their name, email and phone filled in for them. There are no passwords: a visitor enters their email address and clicks the one-time link the blog emails them. Members never have access to the admin site.</td>
		  </tr>
		  <!--- 2026-12-07 (owner): each setting is its own band, alternating with the one before, like the rest of Blog Options. --->
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">When this is on, a "Sign in" link appears in the menu. Sign-in emails use the blog's email settings in <a href="javascript:createAdminInterfaceWindow(39);">Blog Settings</a>.</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">Members you choose in <a href="javascript:createAdminInterfaceWindow(125);">Trusted Commenters</a> have their comments appear straight away, without waiting for your approval, while they're signed in.</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<!--- Sign-in Options opens for Administrators only (2026-11-15). --->
			<td colspan="2" class="#blockClass#">Members can also sign in with their Google, Microsoft or GitHub account.<cfif listFindNoCase(session.roles ?: "", "Administrator")> Set it up in <a href="javascript:createAdminInterfaceWindow(127, 'google');">Sign-in Options</a>.<cfelse> An Administrator can set it up in Sign-in Options.</cfif></td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="memberAccountsEnabled">Member accounts:</label></td>
			<td class="#blockClass#"><input type="checkbox" class="k-checkbox" id="memberAccountsEnabled" name="memberAccountsEnabled" value="1"<cfif memberSettings.enabled> checked</cfif>></td>
		  </tr>
		  <!--- No blog email address (2026-10-17): sign-in links can't be sent, so member accounts stay hidden from visitors
		  (Members.cfc isEnabled) - said here, and asked when the box is checked. --->
		  <cfif not application.members.canSendEmail()>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#"><b>Visitors can't sign in yet:</b> sign-in links are sent by email, and the blog's email address isn't filled in. Add it in <a href="javascript:createAdminInterfaceWindow(39);">Blog Settings</a><cfif memberSettings.enabled>; member accounts appear on the site as soon as it is</cfif>.</td>
		  </tr>
		  <script>
			$("##memberAccountsEnabled").on("change", function() {
				if (!this.checked) { return; }
				$.when(kendo.ui.ExtYesNoDialog.show({ title: "Email isn't set up", message: "Sign-in links are sent by email, and the blog's email address isn't filled in yet. Member accounts stay hidden from visitors until it is. Open Blog Settings to fill it in now?", icon: "k-ext-question", width: "#application.kendoExtendedUiWindowWidth#" })).done(function(answer) {
					if (answer['button'] === 'Yes') { createAdminInterfaceWindow(39); }
				});
			});
		  </script>
		  </cfif>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">Members can choose "Keep me signed in on this device" when they sign in. This is how long that lasts before they're asked to sign in again.</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="memberRememberDays">Keep signed in:</label></td>
			<td class="#blockClass#"><input type="number" id="memberRememberDays" name="memberRememberDays" class="k-textbox" min="1" max="365" value="#memberSettings.rememberDays#" style="width: 90px;"><span class="k-form-hint">days</span></td>
		  </tr>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <!--- Liked by (2026-12-07, owner): no name attribute, so it isn't sent to saveBlogOptions; postOptionsResult saves it. --->
		  <tr>
			<td colspan="2" class="#blockClass#">When a member likes a comment while signed in, the comment can show their name: "Liked by Ann, Bob and 3 others". Only the names people already show here are used: a member's own name, which they can turn off in My account (a notice by the like button tells them), and yours when you like a comment while signed in to the admin site. Likes from visitors who aren't signed in are counted, never named. Likes on posts never show names.</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="commentLikeNames">Liked by:</label></td>
			<td class="#blockClass#"><input type="checkbox" class="k-checkbox" id="commentLikeNames" value="1" data-saved="#commentLikeNamesOn ? 'true' : 'false'#"<cfif commentLikeNamesOn> checked</cfif>> <label for="commentLikeNames">Show the names of signed-in members who like a comment</label></td>
		  </tr>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right">Members:</td>
			<td class="#blockClass#"><button type="button" class="k-button" onclick="createAdminInterfaceWindow(97);">See members</button></td>
		  </tr>
		</cfoutput>
		</table>
	</div>
	</div>
	</li>

	<!---//***********************************************************************************************
						Live Updates
	//************************************************************************************************--->
	<!--- Live updates (2026-11-07, owner): pages check every so often whether anything changed (api/pulse.cfm), and show
	new comments as they come in. The same check will carry notifications later. Saved with the rest of Blog Options
	(saveBlogOptions, liveUpdatesPosted); read through blog.cfc getLiveUpdates(). --->
	<li>
		Live Updates
	<div class="k-content">
	<div style="padding: 15px;">
		<input type="hidden" name="liveUpdatesPosted" value="1">
		<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
		<table id="liveUpdatesTable" align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" style="table-layout: fixed">
		<colgroup><col style="width: 20%"><col></colgroup>
		<cfoutput>
		  <tr>
			<td colspan="2" class="#blockClass#">While someone is reading, the page checks every so often whether anything has changed, and shows new comments as they come in: on the post, under each post on the front page, and in Recent Comments. The open Comments grid in the admin site updates itself too. Each check is tiny: nothing is read from the database unless something changed, and nothing is checked while the page is in a hidden tab.</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="liveUpdates">Live updates:</label></td>
			<td class="#blockClass#"><input type="checkbox" class="k-checkbox" id="liveUpdates" name="liveUpdates" value="1"<cfif liveUpdateSettings.on> checked</cfif>> <label for="liveUpdates">Check for new comments while people read</label></td>
		  </tr>
		  <!--- 2026-12-07 (owner): each setting is its own band, alternating with the one before, like the rest of Blog Options. --->
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">How often each open page checks. A shorter time shows comments sooner; a longer one means fewer requests to your server when many people are reading. 30 seconds suits most blogs.</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="liveUpdatesSeconds">Check every:</label></td>
			<td class="#blockClass#"><input type="number" id="liveUpdatesSeconds" name="liveUpdatesSeconds" class="k-textbox" min="10" max="600" value="#liveUpdateSettings.seconds#" style="width: 90px;"><span class="k-form-hint"> seconds (10 to 600)</span></td>
		  </tr>
		</cfoutput>
		</table>
	</div>
	</div>
	</li>
			
	<!---//***********************************************************************************************
						Sharing
	//************************************************************************************************--->
	<!--- Share buttons (2026-11-23, owner): under each post, and on pages when chosen. Saved with the rest of Blog Options
	(saveBlogOptions, sharePosted); models/services/Sharing.cfc. --->
	<cfset shareSettings = application.blog.sharing.getSettings()>
	<li>
		Sharing
	<div class="k-content">
	<div style="padding: 15px;">
		<input type="hidden" name="sharePosted" value="1">
		<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
		<table id="sharingTable" align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" style="table-layout: fixed">
		<colgroup><col style="width: 20%"><col></colgroup>
		<cfoutput>
		  <tr>
			<td colspan="2" class="#blockClass#">Buttons under each post that let readers share it. They are plain links to each site's own share page: nothing from Facebook, X or the others is loaded on your pages, and nothing about your readers is sent anywhere until they click. The picture and words the post shows on those sites come from its title, description and cover picture.</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right">Show them:</td>
			<td class="#blockClass#">
				<input type="checkbox" class="k-checkbox" id="sharePosts" name="sharePosts" value="1"<cfif shareSettings.posts> checked</cfif>> <label for="sharePosts">Under posts</label><br>
				<input type="checkbox" class="k-checkbox" id="sharePages" name="sharePages" value="1"<cfif shareSettings.pages> checked</cfif>> <label for="sharePages">On pages too</label> <span class="k-form-hint">(never on booking or shop pages)</span>
			</td>
		  </tr>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">The buttons, in this order. Instagram has no way to take a link from a web page: on a phone its button opens the phone's own share menu, where Instagram is; on a computer it copies the link. Mastodon asks the reader for their server once. More opens the phone's own share menu, and shows only on devices that have one.</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right" valign="top">Buttons:</td>
			<td class="#blockClass#">
				<cfloop array="#application.blog.sharing.getNetworkChoices()#" index="shareChoice">
					<span style="display: inline-block; min-width: 150px; margin: 3px 0;"><input type="checkbox" class="k-checkbox" id="share_#shareChoice.key#" name="shareNetworks" value="#shareChoice.key#"<cfif shareChoice.on> checked</cfif>> <label for="share_#shareChoice.key#"><i class="#shareChoice.icon#" aria-hidden="true" style="width: 18px; text-align: center;"></i> #encodeForHtml(shareChoice.label)#</label></span>
				</cfloop>
			</td>
		  </tr>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">Your X user name, if you have one. A share on X then ends with "via @yourname", and X knows the post is from your account.</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="shareXHandle">X user name:</label></td>
			<td class="#blockClass#">@<input type="text" id="shareXHandle" name="shareXHandle" class="k-textbox" maxlength="16" value="#encodeForHtmlAttribute(shareSettings.xHandle)#" style="width: 200px;"></td>
		  </tr>
		</cfoutput>
		</table>
	</div>
	</div>
	</li>

	<!---//***********************************************************************************************
						Logging
	//************************************************************************************************--->
	<li>
		Logging
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content adminBlocks" width="100%" cellpadding="2" cellspacing="0">
			
		  <cfsilent>
			<!---The first content class in the table should be empty. --->
			<cfset thisContentClass = HtmlUtilsObj.getKendoClass('')>
			<!--- Set the colspan property for borders --->
			<cfset thisColSpan = "2">
		  </cfsilent>
	
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
			  	Galaxie Blog logs all administrative login's and may optionally create log files for all visitors.
			  </td>
		  </tr>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="enableVisitorLog">Enable Visitor Logging:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input id="enableVisitorLog" name="enableVisitorLog" type="checkbox" class="k-checkbox" value="1" <cfif application.logVisitors>checked</cfif> />    
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="enableVisitorLog">Enable Visitor Logging:</label>
			</td>
			<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" style="width:80%">
				<input id="enableVisitorLog" name="enableVisitorLog" type="checkbox" class="k-checkbox" value="1" <cfif application.logVisitors>checked</cfif> />    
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
		  <tr valign="middle" height="30px">
			<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
				Visitor logs will fill up pretty quickly and and it is recommended that you only retain the logs several months. Setting this too high may impact blog performance as it floods your database with records; be careful when changing this setting.
			</td>
		  </tr>
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="visitorLogMonths">Months to retain visitor logs:</label>
			</td>
		   </tr>
		   <tr>
			<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
				<script>
					$("#visitorLogMonths").kendoDropDownList({
					});
				</script>
				<select name="visitorLogMonths" id="visitorLogMonths">
					<option value="1" <cfif application.monthsToRetainVisitorLog eq 1>selected</cfif>>1</option>
					<option value="2" <cfif application.monthsToRetainVisitorLog eq 2>selected</cfif>>2</option>
					<option value="3" <cfif application.monthsToRetainVisitorLog eq 3>selected</cfif>>3</option>
					<option value="4" <cfif application.monthsToRetainVisitorLog eq 4>selected</cfif>>4</option>
					<option value="5" <cfif application.monthsToRetainVisitorLog eq 5>selected</cfif>>5</option>
					<option value="6" <cfif application.monthsToRetainVisitorLog eq 6>selected</cfif>>6</option>
				</select>
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		   <tr valign="middle" height="30px">
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
				<label for="visitorLogMonths">Months to retain visitor logs:</label>
			</td>
			<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" style="width:80%">
				<script>
					$("#visitorLogMonths").kendoDropDownList({
					});
				</script>
				<select name="visitorLogMonths" id="visitorLogMonths">
					<option value="1" <cfif application.monthsToRetainVisitorLog eq 1>selected</cfif>>1</option>
					<option value="2" <cfif application.monthsToRetainVisitorLog eq 2>selected</cfif>>2</option>
					<option value="3" <cfif application.monthsToRetainVisitorLog eq 3>selected</cfif>>3</option>
					<option value="4" <cfif application.monthsToRetainVisitorLog eq 4>selected</cfif>>4</option>
					<option value="5" <cfif application.monthsToRetainVisitorLog eq 5>selected</cfif>>5</option>
					<option value="6" <cfif application.monthsToRetainVisitorLog eq 6>selected</cfif>>6</option>
				</select>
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
		  <tr valign="middle" height="30px">
			<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="<cfoutput>#thisColSpan#</cfoutput>">
				Site errors administrative logins are automatically logged to your database. The default retention period for the error and administrative logs is one year. Since the frequency of administrative logins is generally low, setting this to a higher setting should not impact blog performance.
			</td>
		  </tr>
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="adminLogMonths">Retain error and administrative logs for:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<script>
					$("#adminLogMonths").kendoDropDownList({
					});
				</script>
				<select name="adminLogMonths" id="adminLogMonths">
					<option value="1" <cfif application.monthsToRetainAdminLog eq 1>selected</cfif>>1 month</option>
					<option value="2" <cfif application.monthsToRetainAdminLog eq 2>selected</cfif>>2 months</option>
					<option value="3" <cfif application.monthsToRetainAdminLog eq 3>selected</cfif>>3 months</option>
					<option value="4" <cfif application.monthsToRetainAdminLog eq 4>selected</cfif>>4 months</option>
					<option value="5" <cfif application.monthsToRetainAdminLog eq 5>selected</cfif>>5 months</option>
					<option value="6" <cfif application.monthsToRetainAdminLog eq 6>selected</cfif>>6 months</option>
					<option value="7" <cfif application.monthsToRetainAdminLog eq 7>selected</cfif>>7 months</option>
					<option value="8" <cfif application.monthsToRetainAdminLog eq 8>selected</cfif>>8 months</option>
					<option value="9" <cfif application.monthsToRetainAdminLog eq 9>selected</cfif>>9 months</option>
					<option value="10" <cfif application.monthsToRetainAdminLog eq 10>selected</cfif>>10 months</option>
					<option value="11" <cfif application.monthsToRetainAdminLog eq 11>selected</cfif>>11 months</option>
					<option value="12" <cfif application.monthsToRetainAdminLog eq 12>selected</cfif>>12 months</option>
					<option value="15" <cfif application.monthsToRetainAdminLog eq 15>selected</cfif>>1 year and 3 months</option>
					<option value="18" <cfif application.monthsToRetainAdminLog eq 18>selected</cfif>>1 year and 6 months</option>
					<option value="21" <cfif application.monthsToRetainAdminLog eq 21>selected</cfif>>1 year and 9 months</option>
					<option value="24" <cfif application.monthsToRetainAdminLog eq 24>selected</cfif>>2 years</option>
				</select>
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr valign="middle" height="30px">
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
				<label for="adminLogMonths">Months to retain error and administrative logs:</label>
			</td>
			<td valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
				<script>
					$("#adminLogMonths").kendoDropDownList({
					});
				</script>
				<select name="adminLogMonths" id="adminLogMonths">
					<option value="1" <cfif application.monthsToRetainAdminLog eq 1>selected</cfif>>1 month</option>
					<option value="2" <cfif application.monthsToRetainAdminLog eq 2>selected</cfif>>2 months</option>
					<option value="3" <cfif application.monthsToRetainAdminLog eq 3>selected</cfif>>3 months</option>
					<option value="4" <cfif application.monthsToRetainAdminLog eq 4>selected</cfif>>4 months</option>
					<option value="5" <cfif application.monthsToRetainAdminLog eq 5>selected</cfif>>5 months</option>
					<option value="6" <cfif application.monthsToRetainAdminLog eq 6>selected</cfif>>6 months</option>
					<option value="7" <cfif application.monthsToRetainAdminLog eq 7>selected</cfif>>7 months</option>
					<option value="8" <cfif application.monthsToRetainAdminLog eq 8>selected</cfif>>8 months</option>
					<option value="9" <cfif application.monthsToRetainAdminLog eq 9>selected</cfif>>9 months</option>
					<option value="10" <cfif application.monthsToRetainAdminLog eq 10>selected</cfif>>10 months</option>
					<option value="11" <cfif application.monthsToRetainAdminLog eq 11>selected</cfif>>11 months</option>
					<option value="12" <cfif application.monthsToRetainAdminLog eq 12>selected</cfif>>12 months</option>
					<option value="15" <cfif application.monthsToRetainAdminLog eq 15>selected</cfif>>1 year and 3 months</option>
					<option value="18" <cfif application.monthsToRetainAdminLog eq 18>selected</cfif>>1 year and 6 months</option>
					<option value="21" <cfif application.monthsToRetainAdminLog eq 21>selected</cfif>>1 year and 9 months</option>
					<option value="24" <cfif application.monthsToRetainAdminLog eq 24>selected</cfif>>2 years</option>
				</select>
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
			
	<!---//***********************************************************************************************
						Google Analytics GTAG String
	//************************************************************************************************--->
	<li>
		Google Analytics
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content adminBlocks" width="100%" cellpadding="2" cellspacing="0">
		  <cfsilent>
			<!---The first content class in the table should be empty. --->
			<cfset thisContentClass = HtmlUtilsObj.getKendoClass('')>
			<!--- Set the colspan property for borders --->
			<cfset thisColSpan = "2">
		  </cfsilent>
				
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
		  <tr>
			<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>"> 
				<p>Google Analytics may be incorporated to determine your page traffic trends. To use Google Analytics, you must first obtain a free Google GTAG string, see <a href="https://developers.google.com/tag-platform/gtagjs/install">https://developers.google.com/tag-platform/gtagjs/install</a> for more information.</p>
				
				<p>To use Google Analytics, enter in the GTAG strings below (ie G-XXXXXX). If you have more than one GTAG string, separate them with comma's. You can enter as many GTAG strings below as you need. You don't need to do anything else other than to enter in your GTAG string(s), if a string is found, Galaxie Blog will configure Google Analytics for you.</p>
			</td>
		  </tr>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="googleAnalyticsString">Google GTAG String(s):</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="text" name="googleAnalyticsString" id="googleAnalyticsString" value="<cfoutput>#googleAnalyticsString#</cfoutput>" class="k-textbox" style="width: 50%" />
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">
				<label for="googleAnalyticsString">Google GTAG String(s):</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="text" name="googleAnalyticsString" id="googleAnalyticsString" value="<cfoutput>#googleAnalyticsString#</cfoutput>" class="k-textbox" style="width: 50%" />
			</td>
		  </tr>
		</cfif>
		  <!--- Ask visitors first (2026-10-31, owner; Privacy.cfc consentNeeded): on by default. The hidden field tells the save that the
		  box was on the form, so an unchecked box (which browsers don't send) switches the banner off. --->
		  <tr>
			<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>" style="padding: 8px 12px;">
				<input type="hidden" name="analyticsConsentBannerOnForm" value="1">
				<label><input type="checkbox" class="k-checkbox" name="analyticsConsentBanner" value="1"<cfif application.events.getSetting(0, "analyticsConsentBanner", "1") neq "0"> checked</cfif>> Ask visitors before Google Analytics runs</label>
				<div class="k-form-hint">A small banner asks each visitor; Google Analytics loads only for those who agree, and a "Privacy choices" link in the footer lets them change their mind. Many countries require this. Uncheck it only if you have another way of asking.</div>
			</td>
		  </tr>
		  <!-- Border -->
		  <tr height="2px" class="containerWidths">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
			  
		  <!-- Border -->
		  <tr height="2px">
			<td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		</table>
	</div>
	</div>
	</li>
		
					
	<!---//***********************************************************************************************
						Azure Maps
	//************************************************************************************************--->
	<li>
		Azure Maps Library
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content adminBlocks" width="100%" cellpadding="2" cellspacing="0">
			
		  <cfsilent>
			<!---The first content class in the table should be empty. --->
			<cfset thisContentClass = HtmlUtilsObj.getKendoClass('')>
			<!--- Set the colspan property for borders --->
			<cfset thisColSpan = "2">
		  </cfsilent>
			 
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
			  	Galaxie Blog has the ability to generate static maps and map routes using the Azure Maps API. To generate a static or route, create or edit a post and click on the <b>Enclosure Editor</b> button. This will bring up an editor and it will allow you to easilly generate both static and map routes using a wysiwyg interface.  You may also embed maps within any post. You will need to sign up for an Azure maps API key to add this functionality. With moderate usage, this key is free, however, you should check the Azure Maps site for pricing information.
			  </td>
		  </tr>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="azureMapsApiKey">Azure Maps API Key:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<textarea name="azureMapsApiKey" id="azureMapsApiKey" rows="2" class="k-textbox" style="width: 95%; resize: none; word-break: break-all;"><cfoutput>#encodeForHtml(azureMapsApiKey)#</cfoutput></textarea>
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="azureMapsApiKey">Azure Maps API Key:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<textarea name="azureMapsApiKey" id="azureMapsApiKey" rows="2" class="k-textbox" style="width: 95%; resize: none; word-break: break-all;"><cfoutput>#encodeForHtml(azureMapsApiKey)#</cfoutput></textarea>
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
			  
	<!---//***********************************************************************************************
						Disqus
	//************************************************************************************************--->
	<li>
		Disqus Library
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content adminBlocks" width="100%" cellpadding="2" cellspacing="0">
			
		  <cfsilent>
			<!---The first content class in the table should be empty. --->
			<cfset thisContentClass = HtmlUtilsObj.getKendoClass('')>
			<!--- Set the colspan property for borders --->
			<cfset thisColSpan = "2">
		  </cfsilent>
			 
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
			  	Disqus is an optional library that you can use to allow users to interact with your site and add comments. Disqus is fully integrated into Galaxie Blog and it only needs a few free keys provided by Disqus. There are some advantages and disadvantages to consider when using Disqus. It offers numerous tools to analyze your users and can cut down on spam significantly, however, it also requires the users to log into their own social media account to interact with your site. This may limit the number of comments that you receive on your site. It also requies loading additional external libraries that may cause a small performance hit if you choose to use it. Please see the Disqus site at <a href="https://disqus.com/">https://disqus.com/</a> for more information.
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
				<label for="includeDisqus">Include Disqus:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="checkbox" class="k-checkbox" name="includeDisqus" id="includeDisqus" value="1" <cfif includeDisqus>checked</cfif> />
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="includeDisqus">Include Disqus:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="checkbox" class="k-checkbox" name="includeDisqus" id="includeDisqus" value="1" <cfif includeDisqus>checked</cfif> />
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
				<label for="disqusBlogIdentifier">Disqus Blog Identifier:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="text" name="disqusBlogIdentifier" id="disqusBlogIdentifier" value="<cfoutput>#disqusBlogIdentifier#</cfoutput>" class="k-textbox" style="width: 95%" />
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="disqusBlogIdentifier">Disqus Blog Identifier:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="text" name="disqusBlogIdentifier" id="disqusBlogIdentifier" value="<cfoutput>#disqusBlogIdentifier#</cfoutput>" class="k-textbox" style="width: 50%" />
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
				<label for="disqusApiKey">Disqus API Key:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="text" name="disqusApiKey" id="disqusApiKey" value="<cfoutput>#disqusApiKey#</cfoutput>" class="k-textbox" style="width: 95%" /> 
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="disqusApiKey">Disqus API Key:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="text" name="disqusApiKey" id="disqusApiKey" value="<cfoutput>#disqusApiKey#</cfoutput>" class="k-textbox" style="width: 95%" /> 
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
				<label for="disqusApiSecret">Disqus API Secret:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="text" name="disqusApiSecret" id="disqusApiSecret" value="<cfoutput>#disqusApiSecret#</cfoutput>" class="k-textbox" style="width: 95%" />
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="disqusApiSecret">Disqus API Secret:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="text" name="disqusApiSecret" id="disqusApiSecret" value="<cfoutput>#disqusApiSecret#</cfoutput>" class="k-textbox" style="width: 95%" />
			</td>
		  </tr>
		</cfif>	
		<!--- The following fields are no longer needed (as of 2021) --->
		<!--- Start depracted disqus fields
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <cfsilent>
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  </cfsilent>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="disqusAuthTokenKey">Disqus Auth Token Key:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="text" name="disqusAuthTokenKey" id="disqusAuthTokenKey" value="<cfoutput>#disqusAuthTokenKey#</cfoutput>" class="k-textbox" style="width: 95%" />
			</td>
		  </tr>
		<cfelse>
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="disqusAuthTokenKey">Disqus Auth Token Key:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="text" name="disqusAuthTokenKey" id="disqusAuthTokenKey" value="<cfoutput>#disqusAuthTokenKey#</cfoutput>" class="k-textbox" style="width: 50%" />
			</td>
		  </tr>
		</cfif>	  
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <cfsilent>
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  </cfsilent>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="disqusAuthUrl">Disqus Auth URL:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="text" name="disqusAuthUrl" id="disqusAuthUrl" value="<cfoutput>#disqusAuthUrl#</cfoutput>" class="k-textbox" style="width: 95%" />
			</td>
		  </tr>
		<cfelse>
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="disqusAuthUrl">Disqus Auth URL:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="text" name="disqusAuthUrl" id="disqusAuthUrl" value="<cfoutput>#disqusAuthUrl#</cfoutput>" class="k-textbox" style="width: 50%" />
			</td>
		  </tr>
		</cfif>	  
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <cfsilent>
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  </cfsilent>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="disqusAuthTokenUrl">Disqus Auth Token URL:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="text" name="disqusAuthTokenUrl" id="disqusAuthTokenUrl" value="<cfoutput>#disqusAuthTokenUrl#</cfoutput>" class="k-textbox" style="width: 95%" />
			</td>
		  </tr>
		<cfelse>
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="disqusAuthTokenUrl">Disqus Auth Token URL:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="text" name="disqusAuthTokenUrl" id="disqusAuthTokenUrl" value="<cfoutput>#disqusAuthTokenUrl#</cfoutput>" class="k-textbox" style="width: 50%" />
			</td>
		  </tr>
		</cfif>	
		End depracated disqus fields
		--->
		  <!-- Border -->
		  <tr height="2px">
			<td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		</table>
	</div>
	</div>
	</li>
			  
	<!---//***********************************************************************************************
						Greensock
	//************************************************************************************************--->
	<li>
		Greensock Animation Library
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content adminBlocks" width="100%" cellpadding="2" cellspacing="0">
		  <cfsilent>
			<!---The first content class in the table should be empty. --->
			<cfset thisContentClass = HtmlUtilsObj.getKendoClass('')>
			<!--- Set the colspan property for borders --->
			<cfset thisColSpan = "2">
		  </cfsilent>
				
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
		  <tr>
			<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>"> 
				<p>GreenSock (GSAP) is a free animation library. Galaxie Blog uses it for scenes and for the older parallax (ScrollMagic) posts, and loads it only on pages that use an animation. When it is switched off, scenes on posts show their pictures and text without movement, and the Scenes windows explain how to switch it back on.</p>
			</td>
		  </tr>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="includeGsap">Include GSAP:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="checkbox" class="k-checkbox" name="includeGsap" id="includeGsap" value="1" <cfif includeGsap>checked</cfif>>
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="includeGsap">Include GSAP:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="checkbox" class="k-checkbox" name="includeGsap" id="includeGsap" value="1" <cfif includeGsap>checked</cfif>>
			</td>
		  </tr>
		</cfif>
		  <!--- Where GreenSock loads from (2026-10-20, moved here from the Scenes window): saved as soon as it is picked. --->
		  <cfset gsapLibrarySource = application.blog.getScenes().getSetting("librarySource", "cdn")>
		  <cfset gsapLocalFiles = application.blog.getScenes().getLocalLibraryFiles()>
		  <cfset gsapHasLocal = arrayFind(gsapLocalFiles, "gsap.min.js") and arrayFind(gsapLocalFiles, "ScrollTrigger.min.js")>
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  <tr height="1px"><td colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td></tr>
		  <tr>
			<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
				<p>Load it from Cloudflare's network (cdnjs), which is fast, with this server as a backup; or from this server only, if you'd rather visitors' browsers didn't contact a third party.<cfif not gsapHasLocal> This server doesn't have the files yet (assets/libs/gsap3/), so that choice isn't available.</cfif></p>
				<label><input type="radio" class="k-radio" name="gsapLibrarySource" value="cdn" onchange="saveGsapLibrarySource();"<cfif gsapLibrarySource neq "local" or not gsapHasLocal> checked</cfif>> Cloudflare (cdnjs), with this server as a backup</label><br>
				<label><input type="radio" class="k-radio" name="gsapLibrarySource" value="local" onchange="saveGsapLibrarySource();"<cfif gsapLibrarySource eq "local" and gsapHasLocal> checked</cfif><cfif not gsapHasLocal> disabled</cfif>> This server only</label>
				<span id="gsapLibrarySaved" class="k-form-hint"></span>
				<script>
					function saveGsapLibrarySource() {
						jQuery.ajax({
							type: "post",
							url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=saveSceneSettings",
							data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", librarySource: $("input[name=gsapLibrarySource]:checked").val() },
							dataType: "json",
							success: function (response) {
								if (typeof response === "string") { try { response = JSON.parse(response); } catch (e) {} }
								$("#gsapLibrarySaved").text(response && response.success ? "Saved." : ((response && response.errorMessage) || "Could not save."));
							},
							error: function (jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } }
						});
					}
				</script>
			</td>
		  </tr>
		  <!-- Border -->
		  <tr height="2px" class="containerWidths">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
			  
		  <!-- Border -->
		  <tr height="2px">
			<td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		</table>
	</div>
	</div>
	</li>
			  
	<!---//***********************************************************************************************
						Bing Maps
	//************************************************************************************************--->
	<li>
		Bing Maps Library (retired)
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content adminBlocks" width="100%" cellpadding="2" cellspacing="0">
			
		  <cfsilent>
			<!---The first content class in the table should be empty. --->
			<cfset thisContentClass = HtmlUtilsObj.getKendoClass('')>
			<!--- Set the colspan property for borders --->
			<cfset thisColSpan = "2">
		  </cfsilent>
			 
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr height="1px">
			  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
			  	Bing Maps will retire for free user accounts on June 30th 2025. If you have an enterprise account, Bing Maps for enterprise clients can still be used until June 30th 2028. If you're looking for map capabilities and you're not an enterprise customer, create an Azure Maps account and enter your key in the Azure Maps field above.
			  </td>
		  </tr>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		<cfif session.isMobile>
		  <tr valign="middle">
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<label for="bingMapsApiKey">Bing Maps API Key:</label>
			</td>
		   </tr>
		   <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<input type="text" name="bingMapsApiKey" id="bingMapsApiKey" value="<cfoutput>#bingMapsApiKey#</cfoutput>" class="k-textbox" style="width: 95%" />
			</td>
		  </tr>
		<cfelse><!---<cfif session.isMobile>--->
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%"> 
				<label for="bingMapsApiKey">Bing Maps API Key:</label>
			</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>">
				<input type="text" name="bingMapsApiKey" id="bingMapsApiKey" value="<cfoutput>#bingMapsApiKey#</cfoutput>" class="k-textbox" style="width: 95%" />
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
	</ul>

	<br/><br/>
	<button id="optionsSubmit" name="optionsSubmit" class="k-button k-primary" type="button">Submit</button>

	<!--- Notes (2026-10-22): a private note on these settings, at the bottom of the window. --->
	<cfset notesKind = "blogOptions"><cfset notesItemId = 1><cfset notesLayout = "div"><cfinclude template="adminNotes.cfm">
