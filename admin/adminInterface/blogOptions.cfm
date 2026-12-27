	<!---<cfdump var="#application.BlogOptionDbObj#">--->
			
	<!--- Blog options --->
	<cfscript>
		maxEntries = application.BlogOptionDbObj.getEntriesPerBlogPage();
		commentModeration = application.BlogOptionDbObj.getBlogModerated();
		UseCaptcha = application.BlogOptionDbObj.getUseCaptcha();
		gravatarsAllowed = application.BlogOptionDbObj.getAllowGravatar();
		// Get the blog options from the Blog Option object
		blogOptionId = application.BlogOptionDbObj.getBlogOptionId();
		jQueryCDNPath = application.BlogOptionDbObj.getJQueryCDNPath();
		kendoCommercial = application.BlogOptionDbObj.getKendoCommercial();
		kendoFolderPath = application.BlogOptionDbObj.getKendoFolderPath();
		deferKendoCommercialOnPublicSite = application.deferKendoCommercialOnPublicSite;
		useSsl = application.BlogOptionDbObj.getUseSsl();
		serverRewriteRuleInPlace = application.BlogOptionDbObj.getServerRewriteRuleInPlace();
		deferScriptsAndCss = application.BlogOptionDbObj.getDeferScriptsAndCss();
		minimizeCode = application.BlogOptionDbObj.getMinimizeCode();
		disableCache = application.BlogOptionDbObj.getDisableCache();
		includeGsap = application.BlogOptionDbObj.getIncludeGsap();
		includeDisqus = application.BlogOptionDbObj.getIncludeDisqus();
		defaultMediaPlayer = application.BlogOptionDbObj.getDefaultMediaPlayer();
		backgroundImageResolution = application.BlogOptionDbObj.getBackgroundImageResolution();
		googleAnalyticsString = application.BlogOptionDbObj.getGoogleAnalyticsString();
		// Note: the API for Disqus changed recently, now we only need the blog identifier and the API Key. I am keeping the secret field for potential future use
		disqusBlogIdentifier = application.BlogOptionDbObj.getDisqusBlogIdentifier();
		disqusApiKey = application.BlogOptionDbObj.getDisqusApiKey();
		disqusApiSecret = application.BlogOptionDbObj.getDisqusApiSecret();
		// The following 3 Disqus vars are no longer needed.
		disqusAuthTokenKey = application.BlogOptionDbObj.getDisqusAuthTokenKey();
		disqusAuthUrl = application.BlogOptionDbObj.getDisqusAuthUrl();
		disqusAuthTokenUrl = application.BlogOptionDbObj.getDisqusAuthTokenUrl();
		azureMapsApiKey = application.BlogOptionDbObj.getAzureMapsApiKey();
		bingMapsApiKey = application.BlogOptionDbObj.getBingMapsApiKey();
		facebookAppId = application.BlogOptionDbObj.getFacebookAppId();
		twitterAppId = application.BlogOptionDbObj.getTwitterAppId();
		defaultImageQuality = application.BlogOptionDbObj.getDefaultImageQuality();
		videoMaxFileSizeMB = application.BlogOptionDbObj.getVideoMaxFileSizeMB();
		noImageFallbackMode = application.BlogOptionDbObj.getNoImageFallbackMode();
		// 5.0: how post heroes are shown; an older 'scene' means held (Renderer.cfc getPostHeroStyle).
		postHeroStyle = createObject("component", application.rendererComponentPath).getPostHeroStyle("");
		heroCarouselImageCount = application.BlogOptionDbObj.getHeroCarouselImageCount();
		heroPoolDisplayMode = application.BlogOptionDbObj.getHeroPoolDisplayMode();
		// The generated pictures' shapes and motion (11-03): settings, read here and saved by saveBlogOptions.
		fallbackArtShapes = application.events.getSetting(0, "fallbackArtShapes", "straight");
		fallbackArtMotion = application.events.getSetting(0, "fallbackArtMotion", "");
		fallbackArtSpeed = application.events.getSetting(0, "fallbackArtSpeed", "");
		releasedPostEmailMode = application.blog.getReleasedPostEmailMode();
		// Payments (2026-10-14): never includes a secret - see Payments.cfc getSettings.
		paymentSettings = application.payments.getSettings();
		// Member accounts (2026-10-15) - see Members.cfc.
		memberSettings = application.members.getSettings();
		// Liked by (2026-12-07, owner): names on comment likes. Saved after the rest of Blog Options, through api/Comments.cfc saveCommentLikeNames.
		try {
			commentLikeNamesOn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.CommentReactions" : "models.CommentReactions").init().namesOn();
		} catch (any cfcatch) {
			commentLikeNamesOn = true;
		}
		// Edit comments (2026-12-12, owner): how long members can change their comment. Saved after the rest of Blog Options, through api/Comments.cfc saveCommentEditMinutes.
		try {
			commentEditMinutes = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.CommentEdits" : "models.CommentEdits").init().getWindowMinutes();
		} catch (any cfcatch) {
			commentEditMinutes = 60;
		}
		// Live Updates (2026-11-07) - see blog.cfc getLiveUpdates.
		liveUpdateSettings = application.blog.visitors.getLiveUpdates();
		// Visitor paths (2026-12-20) - see models/services/VisitorPaths.cfc.
		visitorPathSettings = application.blog.getVisitorPaths().getSettings();
		paymentCurrencies = application.payments.getCurrencies();
		paymentStatus = application.payments.getStatus();
		// The azureMapsApiKey is a new variable and it may be null.
		if (!isDefined("azureMapsApiKey")) {
			azureMapsApiKey = "";
		}
	</cfscript>
		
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
			<!--- Search and Analytics (2026-12-11): a home page search setting that's too long, or structured data that isn't JSON, saves nothing. --->
			if (response && response.settingErrors && response.settingErrors.length){
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Please check the search settings", message: $("<div>").text(response.settingErrors.join(" ")).html(), icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }));
				return;
			}
			<!--- Liked by (2026-12-07) and Edit comments (2026-12-12): their own calls, so saveBlogOptions doesn't change; the window closes
			when they're done. --->
			var extraSaves = [];
			var likeNames = $("#commentLikeNames");
			if (likeNames.length && likeNames.data("saved") !== likeNames.prop("checked")) {
				extraSaves.push(jQuery.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Comments.cfc?method=saveCommentLikeNames", dataType: "json",
					data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", on: likeNames.prop("checked") ? "1" : "0" } }));
			}
			var editMinutes = $("#commentEditMinutes");
			if (editMinutes.length && String(editMinutes.data("saved")) !== String(editMinutes.val())) {
				extraSaves.push(jQuery.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Comments.cfc?method=saveCommentEditMinutes", dataType: "json",
					data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", minutes: Math.max(0, Math.round(Number(editMinutes.val()) || 0)) } }));
			}
			if (extraSaves.length) {
				<!--- Each one is waited for, whether it worked or not. --->
				$.when.apply($, $.map(extraSaves, function (x) { return x.then(null, function () { return $.Deferred().resolve(); }); }))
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
				if (wanted === "yourprofiles") { wanted = "sitessocialaccounts"; } // its name until 2026-12-17
				var section = $("#blogOptionsPanelBar > li").filter(function() {
					var title = $(this).children(".k-link, .k-panelbar-link, span").first().text();
					return $.trim(title).replace(/[^A-Za-z]/g, "").toLowerCase() === wanted;
				}).first();
				if (!section.length) { return; }
				$("#blogOptionsPanelBar").data("kendoPanelBar").expand(section, false);
				<!--- At a field (2026-12-11, the admin home's search): otherArgs is the field's id, or "h-" and a heading's letters.
				The field is placed at the top instead of its section, and lit up for a moment. --->
				var spot = galaxieSettingSpot(section, <cfoutput>#serializeJson(reFind("^[A-Za-z0-9_-]+$", URL.otherArgs ?: "") ? URL.otherArgs : "")#</cfoutput>);
				var tries = 0;
				<!--- The window's content area is what scrolls. Opening the window puts it back at the top once more, so keep
				placing the section at the top for a couple of seconds while the window settles. --->
				var place = setInterval(function() {
					var box = section.closest(".k-window-content");
					var offset = spot.offset().top - box.offset().top - (spot[0] === section[0] ? 0 : 40);
					if (Math.abs(offset - 8) > 4) { box.scrollTop(box.scrollTop() + offset - 8); }
					if (++tries >= 10) { clearInterval(place); }
				}, 250);
				<!--- Stop as soon as the owner scrolls or clicks, so it never fights them. --->
				section.closest(".k-window-content").one("wheel touchstart mousedown keydown", function() { clearInterval(place); });
			})();
			</cfif>
			<!--- Search and Analytics, the home page in search results (2026-12-11): how many characters are left in each box. --->
			$(".homeSeoCount").each(function() {
				var box = $("#" + $(this).data("for"));
				var counter = $(this);
				var max = parseInt(counter.data("max"), 10);
				var show = function() { var left = max - box.val().length; counter.text(left + " characters left").css("color", left < 0 ? "#d9534f" : ""); };
				box.on("input", show);
				show();
			});
			<!--- Payments: a searchable currency list (2026-10-14). --->
			$("#paymentCurrency").kendoDropDownList({ filter: "contains" });
			$("#visitorPathsMaskDays").kendoDropDownList();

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
			Use https if your server has a certificate. Search engines and some of the blog's add-ons need it. <a href="https://galaxieblog.org/settings-and-options-explained#ssl" target="_blank" rel="noopener">Learn more</a>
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
			Takes index.cfm out of your addresses. It needs a rule on your web server: check that the rule works before you check this. <a href="https://galaxieblog.org/settings-and-options-explained#rewrite-rules" target="_blank" rel="noopener">Learn more</a>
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
			Makes pages smaller and faster. Turn it off while you debug code. <a href="https://galaxieblog.org/settings-and-options-explained#minifying" target="_blank" rel="noopener">Learn more</a>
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
	  <cfscript>
		developerCopyValue = application.blog.developerCopyOn();
		developerCopyHint = "Helps find bugs in Galaxie: the error, its address and the stack trace, never form values or visitors' details. Requests from bots looking for pages that don't exist are never sent. Off unless you check it.";
	  </cfscript>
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
	  <cfscript>
		errorDigest = application.blog.getErrorDigest();
		errorEmailModeValue = errorDigest.mode();
		errorDigestHourValue = errorDigest.digestHour();
	  </cfscript>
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
			Makes pages faster. Turn it off while you set up the site, so your changes show at once. <a href="https://galaxieblog.org/settings-and-options-explained#caching" target="_blank" rel="noopener">Learn more</a> 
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
	2026-11-11 (owner): Say Hello and cfblogs.org first, so a blog that was updated rather than installed sees it; Admin Home next.
	2026-12-14 (owner): the rest in this order: Search and Analytics, Sharing, Your profiles (yourProfiles.cfm), Subscriber Email, Member Accounts, Payments, Media
	Uploads, Live Updates, Logging, Visitor Paths (2026-12-20), Jquery Location and Kendo UI, then the libraries. Sections are found by their titles, not their place. --->
	<ul id="blogOptionsPanelBar">
	<!---//***********************************************************************************************
						Say hello (2026-11-04, owner)
	The Site Wizard's two opt-ins, for a blog that is already running: a blog that was updated, not installed, never saw the
	wizard's last screen. Not part of the form: Send sends at once (ProxyController.cfc sendHelloNow, Setup.cfc sendHello).
	//************************************************************************************************--->
	<cfscript>
		helloSentOn = application.events.getSetting(0, "helloSentOn", "");
		cfblogsSentOn = application.events.getSetting(0, "cfblogsSentOn", "");
	</cfscript>
	<li>
		Say Hello and cfblogs.org
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content adminBlocks" width="100%" cellpadding="2" cellspacing="0">
		  <cfsilent>
			<cfscript>
				thisContentClass = HtmlUtilsObj.getKendoClass('');
				thisColSpan = "2";
			</cfscript>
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
		  <!--- Each opt-in is its own row, alternating k-content / k-alt with a line between them, and Send below (2026-12-10, owner). --->
		  <cfsilent><cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)></cfsilent>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
				<p><label><input type="checkbox" class="k-checkbox" id="optionsSayHello"> <b>Say hello</b>: let Galaxie Blog's author know this blog is running.</label><br>
				<span class="k-form-hint">Sends your site's name and address, the Galaxie version, ColdFusion or Lucee, and the database. It helps decide what to work on next. Nothing else is sent.</span></p>
			</td>
		  </tr>
		  <cfsilent><cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)></cfsilent>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
				<p><label><input type="checkbox" class="k-checkbox" id="optionsAddToCfblogs"> <b>Add my blog to cfblogs.org</b></label><br>
				<span class="k-form-hint">Also sends your blog's feed address and the Blog Email Address from <a href="javascript:createAdminInterfaceWindow(39);">Blog Settings</a>, so the author can add it and let you know.</span></p>
			</td>
		  </tr>
		  <cfsilent><cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)></cfsilent>
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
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
	<cfscript>
		upNextChoices = application.blog.getAdminHome().upNextChoices();
		upNextOrder = application.blog.getAdminHome().getUpNextOrder();
	</cfscript>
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
						Search and Analytics (2026-11-11, owner 11-09): IndexNow, the feeds, and Google Analytics
	Search Engines until 2026-12-10, when Google Analytics moved in under IndexNow (owner); each part has its own color.
	Saved with the rest of Blog Options (saveBlogOptions, indexNowPosted); see models/IndexNow.cfc.
	The home page in search results (title, description, structured data) moved in from Configure Homepage on 2026-12-11 (owner)
	and comes first; saved by saveBlogOptions (homeSeoPosted), see models/HomeSeo.cfc. The heading and introductory paragraph went
	back to Configure Homepage the same day (owner), as they are on the page itself.
	//************************************************************************************************--->
	<cfscript>
		indexNowObj = application.blog.getIndexNow();
		indexNowOn = indexNowObj.isOn();
		indexNowTestSite = indexNowObj.isTestSite();
		// Is Production unchecked in Blog Settings (2026-11-18): IndexNow stays off and the box can't be checked.
		indexNowNotProd = not indexNowObj.isProduction();
		homeSeoObj = application.blog.getHomeSeo();
		homeSeo = homeSeoObj.get();
		homeSeoLimits = homeSeoObj.getLimits();
		indexNowKeyUrl = "";
		if (indexNowOn) {
			try {
				indexNowKeyUrl = indexNowObj.keyFileUrl();
			} catch (any cfcatch) {
				indexNowKeyUrl = "";
			}
		}
	</cfscript>
	<li>
		Search and Analytics
	<div class="k-content">
	<div style="padding: 15px;">
		<input type="hidden" name="indexNowPosted" value="1">
		<input type="hidden" name="homeSeoPosted" value="1">
		<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
		<table id="indexNowTable" align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" style="table-layout: fixed">
		<colgroup><col style="width: 20%"><col></colgroup>
		<cfoutput>
		  <!--- The home page in search results (2026-12-10, galaxieblog.org SEO audit: the home page's title was only the blog's name and it had
		  no H1). All optional; empty keeps the blog's title and description, and no heading. In Configure Homepage until 2026-12-11. --->
		  <tr>
			<td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Your home page in search results</h4>What Google and other search engines show for your home page. Say what your site is, in the words people search for. Leave a box empty to use your blog's title and description.</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr valign="top">
			<td align="right" class="#blockClass#"><label for="homeSeoTitle">Search title:</label></td>
			<td class="#blockClass#">
				<input type="text" class="k-textbox" id="homeSeoTitle" name="homeSeoTitle" value="#encodeForHtmlAttribute(homeSeo.title)#" placeholder="#encodeForHtmlAttribute(application.BlogDbObj.getBlogTitle())#" style="width: 95%">
				<div class="k-form-hint" style="display: block;">The blue link in search results and the browser tab. About 50 to 60 characters, eg. "My Blog: Free ColdFusion Blog Software". <span class="homeSeoCount" data-for="homeSeoTitle" data-max="#homeSeoLimits.title#"></span></div>
			</td>
		  </tr>
		  <tr valign="top">
			<td align="right" class="#blockClass#"><label for="homeSeoDescription">Search description:</label></td>
			<td class="#blockClass#">
				<textarea class="k-textbox" id="homeSeoDescription" name="homeSeoDescription" rows="3" style="width: 95%">#encodeForHtml(homeSeo.description)#</textarea>
				<div class="k-form-hint" style="display: block;">The text under the link in search results and on shared links. About 150 characters. <span class="homeSeoCount" data-for="homeSeoDescription" data-max="#homeSeoLimits.description#"></span></div>
			</td>
		  </tr>
		  <!--- The heading and introductory paragraph moved back to Configure Homepage (owner, 2026-12-11): they are on the page itself. --->
		  <tr>
			<td colspan="2" class="#blockClass#"><blockquote class="k-notification-info"><p>Your home page's heading and introduction are in <a href="javascript:createAdminInterfaceWindow(70);">Configure Homepage</a>, Site Introduction. With the search description below left empty, search engines are shown the introduction's first words.</p></blockquote></td>
		  </tr>
		  <tr valign="top">
			<td align="right" class="#blockClass#"><label for="homeSeoJsonLd">Structured data:</label></td>
			<td class="#blockClass#">
				<textarea class="k-textbox" id="homeSeoJsonLd" name="homeSeoJsonLd" rows="5" style="width: 95%;" placeholder='{ "@context": "https://schema.org", "@type": "SoftwareApplication", ... }'>#encodeForHtml(homeSeo.jsonLd)#</textarea>
				<div class="k-form-hint" style="display: block;">Optional, for experts: one JSON-LD block added to your home page only, such as a SoftwareApplication, LocalBusiness or Person. Your home page already tells search engines its WebSite, Organization and Blog. <span class="homeSeoCount" data-for="homeSeoJsonLd" data-max="#homeSeoLimits.jsonLd#"></span></div>
			</td>
		  </tr>
		  <!--- IndexNow --->
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">IndexNow</h4>Tells Bing and other search engines right away when a post changes. <a href="https://galaxieblog.org/search-engines-and-feeds##indexnow" target="_blank" rel="noopener">Learn more</a></td>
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
					<blockquote class="k-notification-info"><p>This is set up as a development site (Is Production isn't checked in <a href="javascript:createAdminInterfaceWindow(39);">Blog Settings</a>), so IndexNow is off. Check Is Production there first, then turn IndexNow on here.</p></blockquote>
				<cfelseif indexNowTestSite>
					<blockquote class="k-notification-info"><p>This blog's address (#encodeForHtml(application.blogHostUrl)#) can't be reached from the internet, so nothing is sent from here. It works once the blog is on its own domain.</p></blockquote>
				<cfelseif indexNowOn and len(indexNowKeyUrl)>
					Your blog proves the changes come from it with a key file, made for you: <a href="#encodeForHtmlAttribute(indexNowKeyUrl)#" target="_blank" rel="noopener">#encodeForHtml(indexNowKeyUrl)#</a>. Keep that file where it is. Each change sent is written to the galaxieIndexNow log.
				<cfelseif indexNowOn>
					<blockquote class="k-notification-warning"><p>The key file couldn't be written to your blog's folder, so nothing can be sent yet. Check that ColdFusion or Lucee may write files there.</p></blockquote>
				<cfelse>
					When you turn it on, your blog makes a small key file in its folder, which tells the search engines the changes really come from your blog.
				</cfif>
			</td>
		  </tr>
		  <!--- Posts in the feed (2026-11-19, owner): how many posts rss.cfm and atom.cfm send at a time. --->
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">Your <a href="#application.blogHostUrl#/rss.cfm" target="_blank" rel="noopener">RSS</a> and <a href="#application.blogHostUrl#/atom.cfm" target="_blank" rel="noopener">Atom</a> feeds send your newest posts, this many at a time (at most 50). Feed readers and other blogs can ask for older ones with <code>?page=2</code>, <code>?page=3</code> and so on.</td>
		  </tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="feedPostCount">Posts in the feed:</label></td>
			<td class="#blockClass#"><input type="number" id="feedPostCount" name="feedPostCount" min="1" max="50" step="1" value="#application.blog.getFeedPostCount()#" class="k-textbox" style="width: 90px;"></td>
		  </tr>
		  <!--- Google Analytics (its own section until 2026-12-10, owner): the IDs and the consent banner. --->
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Google Analytics</h4>Your Google Analytics IDs (eg. G-XXXXXX), separated by commas. That's all it needs. <a href="https://galaxieblog.org/settings-and-options-explained##google-analytics" target="_blank" rel="noopener">Learn more</a></td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		<cfif session.isMobile>
		  <tr>
			<td class="#blockClass#" colspan="2"><label for="googleAnalyticsString">Google GTAG String(s):</label></td>
		  </tr>
		  <tr>
			<td class="#blockClass#" colspan="2"><input type="text" name="googleAnalyticsString" id="googleAnalyticsString" value="#encodeForHtmlAttribute(googleAnalyticsString)#" class="k-textbox" style="width: 95%" /></td>
		  </tr>
		<cfelse>
		  <tr>
			<td class="#blockClass#" align="right"><label for="googleAnalyticsString">Google GTAG String(s):</label></td>
			<td class="#blockClass#"><input type="text" name="googleAnalyticsString" id="googleAnalyticsString" value="#encodeForHtmlAttribute(googleAnalyticsString)#" class="k-textbox" style="width: 50%" /></td>
		  </tr>
		</cfif>
		  <!--- Why it can stay empty (2026-12-23, owner): Galaxie has its own Statistics (window 138). The words (2026-12-24, owner: "add that
		  google analytics is optional, but there are privacy issues and it consumes extra resources that may slow down the site"). --->
		  <tr>
			<td colspan="2" class="#blockClass#" style="padding: 8px 12px;">
				<div class="k-form-hint">Optional. Galaxie has its own Statistics, so you don't need Google Analytics. It sends information about your visitors to Google, may require a cookie consent notice in some countries, and loads extra scripts that can slow your pages. <a href="https://galaxieblog.org/statistics-and-visitor-paths##google-analytics" target="_blank" rel="noopener">Why you don't need Google Analytics</a></div>
			</td>
		  </tr>
		  <!--- Ask visitors first (2026-10-31, owner; Privacy.cfc consentNeeded): on by default. The hidden field tells the save that the
		  box was on the form, so an unchecked box (which browsers don't send) switches the banner off. --->
		  <tr>
			<td colspan="2" class="#blockClass#" style="padding: 8px 12px;">
				<input type="hidden" name="analyticsConsentBannerOnForm" value="1">
				<label><input type="checkbox" class="k-checkbox" name="analyticsConsentBanner" value="1"<cfif application.events.getSetting(0, "analyticsConsentBanner", "1") neq "0"> checked</cfif>> Ask visitors before Google Analytics runs</label>
				<div class="k-form-hint">A small banner asks each visitor; Google Analytics loads only for those who agree, and a "Privacy choices" link in the footer lets them change their mind. Many countries require this. Uncheck it only if you have another way of asking.</div>
			</td>
		  </tr>
		</cfoutput>
		</table>
	</div>
	</div>
	</li>

	<!---//***********************************************************************************************
						Sharing
	//************************************************************************************************--->
	<!--- Share buttons (2026-11-23, owner; right after Search and Analytics since 2026-12-10): under each post, and on pages when chosen. Saved with the rest of Blog Options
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
				<!--- One checkbox a line, with room between them (2026-12-13, owner). --->
				<div style="display: flex; align-items: center; gap: 8px; padding: 4px 0 6px;"><input type="checkbox" class="k-checkbox" id="sharePosts" name="sharePosts" value="1"<cfif shareSettings.posts> checked</cfif>> <label for="sharePosts">Under posts</label></div>
				<div style="display: flex; align-items: center; gap: 8px; flex-wrap: wrap; padding: 6px 0 4px;"><input type="checkbox" class="k-checkbox" id="sharePages" name="sharePages" value="1"<cfif shareSettings.pages> checked</cfif>> <label for="sharePages">On pages too</label> <span class="k-form-hint" style="margin: 0;">(never on booking or shop pages)</span></div>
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
				<!--- Each site is its own tile in a grid, so they're easy to tell apart (2026-12-10, owner). A phone mark shows the
				buttons a phone shows: the first four checked and More, or the first five where there's no share menu
				(includes/templates/content/shareButtons.cfm, max-width 640px). --->
				<!--- The tiles' look is shared with Post to social media's Send a post now (blogContentCss.cfm .galaxieChoiceTiles). --->
				<style>
					##shareNetworkGrid .sharePhoneMark { visibility: hidden; opacity: .75; }
					##shareNetworkGrid .shareNetworkTile.onPhone .sharePhoneMark { visibility: visible; }
					##shareNetworkGrid .shareXEdit { display: none; padding: 0 2px; text-decoration: none; opacity: .8; }
					##shareNetworkGrid .shareXEdit:hover, ##shareNetworkGrid .shareXEdit:focus-visible { opacity: 1; }
					##shareNetworkGrid .shareNetworkTile:has(##share_x:checked) .shareXEdit { display: inline; }
					##shareXWindow .k-form-hint { display: block; margin-top: 6px; }
					##shareXWindow .shareXButtons { display: flex; justify-content: flex-end; gap: 8px; margin-top: 16px; }
				</style>
				<div id="shareNetworkGrid" class="galaxieChoiceTiles">
				<cfloop array="#application.blog.sharing.getNetworkChoices()#" index="shareChoice">
					<div class="shareNetworkTile<cfif shareChoice.on> on</cfif>" data-key="#shareChoice.key#"><input type="checkbox" class="k-checkbox" id="share_#shareChoice.key#" name="shareNetworks" value="#shareChoice.key#"<cfif shareChoice.on> checked</cfif>> <label for="share_#shareChoice.key#"><i class="#shareChoice.icon# shareNetworkIcon" aria-hidden="true"></i> #encodeForHtml(shareChoice.label)#</label><cfif shareChoice.key eq "x"><a href="##" class="shareXEdit" title="X user name" aria-label="X user name"><i class="fa-solid fa-pen" aria-hidden="true"></i></a></cfif><i class="fa-solid fa-mobile-screen-button sharePhoneMark" title="Shows on phones" aria-hidden="true"></i></div>
				</cfloop>
				</div>
				<!--- The X user name (2026-12-13, owner): not shown in the form; it is asked for in a small window as soon as X is ticked, and the
				pencil on the X tile opens it again. It's kept here and saved with the rest of Blog Options, also while X is unticked. --->
				<input type="hidden" id="shareXHandle" name="shareXHandle" value="#encodeForHtmlAttribute(shareSettings.xHandle)#">
				<span class="k-form-hint">Phones show five buttons, so the row fits on one line: the first four you check, then More, which opens the phone's own share menu with every app. Where a phone has no share menu, the first five show. <i class="fa-solid fa-mobile-screen-button" aria-hidden="true"></i> marks the ones a phone shows.</span>
				<script>
					(function () {
						var grid = $("##shareNetworkGrid");
						function markPhone() {
							var count = 0;
							grid.find(".shareNetworkTile").each(function () {
								var tile = $(this), on = tile.find("input").prop("checked");
								tile.toggleClass("on", on);
								var onPhone = on && (tile.data("key") === "native" || count < 4);
								if (on && tile.data("key") !== "native") { count++; }
								tile.toggleClass("onPhone", onPhone);
							});
						}
						grid.on("change", "input", markPhone);
						// The X user name, in a small window (2026-12-13, owner: "pop that form up in a new Kendo window as soon as X is checked").
						// OK puts it in the hidden shareXHandle field, saved with Blog Options' Save; Cancel changes nothing and leaves X ticked.
						var xWin = null;
						function openXName() {
							var box = $('<div style="padding: 4px 2px;"></div>');
							box.append('<p style="margin: 0 0 10px;">Your X user name, if you have one. A share on X then ends with "via @yourname", and X knows the post is from your account.</p>');
							var row = $('<div style="display: flex; align-items: center; gap: 4px;"><label for="shareXHandleBox">@</label></div>').appendTo(box);
							var input = $('<input type="text" id="shareXHandleBox" class="k-textbox" maxlength="16" style="width: 220px; max-width: 100%;">').val($("##shareXHandle").val()).appendTo(row);
							box.append('<span class="k-form-hint">Leave it empty if the blog has no X account. It is saved when you save Blog Options.</span>');
							var buttons = $('<div class="shareXButtons"></div>').appendTo(box);
							function done() { $("##shareXHandle").val($.trim(input.val()).replace(/^@+/, "")); xWin.close(); }
							$('<button type="button" class="k-button k-primary">OK</button>').on("click", done).appendTo(buttons);
							$('<button type="button" class="k-button">Cancel</button>').on("click", function () { xWin.close(); }).appendTo(buttons);
							input.on("keydown", function (e) { if (e.key === "Enter") { e.preventDefault(); done(); } });
							xWin = $('<div id="shareXWindow"></div>').appendTo("body").append(box).kendoWindow({
								title: "X user name", modal: true, width: "#session.isMobile ? '92%' : '440px'#", actions: ["Close"],
								close: function () { var w = xWin; xWin = null; setTimeout(function () { try { w.destroy(); } catch (e) {} }, 0); $("##share_x").trigger("focus"); }
							}).data("kendoWindow");
							xWin.center().open();
							setTimeout(function () { input.trigger("focus").trigger("select"); }, 50);
						}
						grid.on("change", "##share_x", function () { if (this.checked && !xWin) { openXName(); } });
						grid.on("click", ".shareXEdit", function (e) { e.preventDefault(); if (!xWin) { openXName(); } });
						markPhone();
					})();
				</script>
			</td>
		  </tr>
		</cfoutput>
		</table>
	</div>
	</div>
	</li>

	<!---//***********************************************************************************************
						Site's social accounts (2026-12-14: moved here from Integrations, owner; Your profiles until 2026-12-17)
	//************************************************************************************************--->
	<cfinclude template="yourProfiles.cfm">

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
			<cfscript>
				thisContentClass = HtmlUtilsObj.getKendoClass('');
				// Set the colspan property for borders
				thisColSpan = "2";
			</cfscript>
		  </cfsilent>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
				<p>Choose what happens when you save a blog post with Released checked. A post scheduled for a later date is always emailed to your subscribers when it goes live, whatever you choose here. Pages are never emailed.</p>
				<cfif not application.blog.isProductionSite()><p><b>This is a test site</b> (Is Production isn't checked in Blog Settings), so your subscribers are never emailed about posts. Each of these emails goes only to the blog's own address, as a test copy.</p></cfif>
			</td>
		  </tr>
		  <!--- The choice is its own row, the next color, with room between the two radio buttons (2026-12-10, owner). --->
		  <cfsilent><cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)></cfsilent>
		  <!-- Border -->
		  <tr height="2px">
			  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
		  </tr>
		  <tr>
			<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%">When a post is released:</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" style="padding-top: 10px; padding-bottom: 10px;">
				<label style="display: block; margin-bottom: 10px;"><input type="radio" class="k-radio" name="releasedPostEmailMode" value="prompt" <cfif releasedPostEmailMode neq "auto">checked</cfif>> Ask me each time I save a released post</label>
				<label style="display: block;"><input type="radio" class="k-radio" name="releasedPostEmailMode" value="auto" <cfif releasedPostEmailMode eq "auto">checked</cfif>> Email my subscribers automatically the first time a post is released</label>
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
			<td colspan="2" class="#blockClass#"><blockquote class="k-notification-warning"><p><b>Visitors can't sign in yet:</b> sign-in links are sent by email, and the blog's email address isn't filled in. Add it in <a href="javascript:createAdminInterfaceWindow(39);">Blog Settings</a><cfif memberSettings.enabled>; member accounts appear on the site as soon as it is</cfif>.</p></blockquote></td>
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
			<td colspan="2" class="#blockClass#">Show who liked a comment, eg. "Liked by Ann, Bob and 3 others". Only members who are signed in are named. <a href="https://galaxieblog.org/comments-and-moderation##comment-likes" target="_blank" rel="noopener">Learn more</a></td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="commentLikeNames">Liked by:</label></td>
			<td class="#blockClass#"><input type="checkbox" class="k-checkbox" id="commentLikeNames" value="1" data-saved="#commentLikeNamesOn ? 'true' : 'false'#"<cfif commentLikeNamesOn> checked</cfif>> <label for="commentLikeNames">Show the names of signed-in members who like a comment</label></td>
		  </tr>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <!--- Edit comments (2026-12-12, owner): no name attribute, so it isn't sent to saveBlogOptions; postOptionsResult saves it. --->
		  <tr>
			<td colspan="2" class="#blockClass#">How long members can change their own comment after posting it, while they're signed in. The comment then says "edited". With comment moderation on, a change by a member who isn't on your <a href="javascript:createAdminInterfaceWindow(125);">Trusted Commenters</a> list waits for your approval again. 0 turns editing off. You can always edit any comment yourself.</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="commentEditMinutes">Edit comments:</label></td>
			<td class="#blockClass#"><input type="number" id="commentEditMinutes" class="k-textbox" min="0" max="43200" step="1" value="#commentEditMinutes#" data-saved="#commentEditMinutes#" style="width: 90px;"><span class="k-form-hint">minutes (60 = one hour)</span></td>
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
			<td class="#blockClass#" colspan="2"><blockquote class="k-notification-warning"><p><b>Your saved Stripe secrets can't be read any more</b> (galaxie.ini.cfm, which holds the key they were saved with, was replaced). Enter them again below.</p></blockquote></td>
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
		  <tr><td colspan="2" class="#blockClass#"><blockquote class="k-notification-info"><p>While test mode is checked, the test keys are used and no real money moves: pay with Stripe's test card 4242 4242 4242 4242, any future date and any 3 digits. Uncheck it when you're ready to take real payments.</p></blockquote></td></tr>
		  <!--- The callout, what's still needed and the Test mode checkbox are one section, with no line inside it, so the callout
		  clearly goes with Test mode (2026-12-10, owner). --->
		  <tr><td colspan="2" class="#blockClass#"><cfif paymentStatus.ready>Ready to take #paymentStatus.testMode ? 'test' : 'real'# payments.<cfelse>Still needed for #paymentStatus.testMode ? 'test' : 'real'# payments: #encodeForHtml(arrayToList(paymentStatus.missing, ', '))#.</cfif></td></tr>
		  <tr>
			<td class="#blockClass#" align="right" valign="top"><label for="paymentTestMode">Test mode:</label></td>
			<td class="#blockClass#">
				<input type="checkbox" class="k-checkbox" id="paymentTestMode" name="paymentTestMode" value="1"<cfif paymentSettings.testMode> checked</cfif>>				
			</td>
		  </tr>
		</cfoutput>
		<!--- The same three keys for each mode. --->
		<cfloop list="Test,Live" index="paymentMode">
			<cfscript>
				modeKeys = paymentMode eq "Test" ? paymentSettings.test : paymentSettings.live;
				modePrefix = paymentMode eq "Test" ? "test" : "live";
			</cfscript>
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
			<td colspan="2" class="#blockClass#">Stripe tells your blog when a payment goes through. Add this address in Stripe as a webhook and paste its signing secret above. <a href="https://galaxieblog.org/taking-payments-with-stripe##the-webhook" target="_blank" rel="noopener">How to set it up</a></td>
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
						Media Uploads
	//************************************************************************************************--->
	<li>
		Media Uploads
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content adminBlocks" width="100%" cellpadding="2" cellspacing="0">
		  <cfsilent>
			<!---The first content class in the table should be empty. --->
			<cfscript>
				thisContentClass = HtmlUtilsObj.getKendoClass('');
				// Set the colspan property for borders
				thisColSpan = "2";
			</cfscript>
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
				<p>The starting quality and size for new uploads, and the largest video you can upload. <a href="https://galaxieblog.org/image-optimization-and-webp#quality" target="_blank" rel="noopener">Learn more</a></p>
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
		<!--- No-Image Fallback is its own block: the next color, so it doesn't share Popular Blogs' background (2026-12-10, owner). --->
		<cfsilent>
		<cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		</cfsilent>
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
				<p>What a post with no picture shows. <a href="https://galaxieblog.org/fallbacks-and-hero-pictures" target="_blank" rel="noopener">Learn more</a></p>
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
				<cfscript>
					heroCardsId = "postHeroStyle";
					heroCardsName = "postHeroStyle";
					heroCardsValue = postHeroStyle;
					heroCardsBlogChoice = "";
					heroCardsSmall = false;
				</cfscript>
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
			<td colspan="2" class="#blockClass#">New comments show while someone is reading, without reloading the page. <a href="https://galaxieblog.org/comments-and-moderation##new-comments-appear-on-their-own" target="_blank" rel="noopener">Learn more</a></td>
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
						Logging
	//************************************************************************************************--->
	<li>
		Logging
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content adminBlocks" width="100%" cellpadding="2" cellspacing="0">
			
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
				<!--- 2026-12-18 (owner): the Statistics summary outlives the log; 12 months is the default now. --->
				How long each visit is kept in the Visitor Log. 12 months suits most blogs; lower it if the database grows too large or the Visitor Log gets slow.
				The Statistics charts aren't affected: each day's numbers (people, visits, reads, sources, countries) are added up before old visits are deleted, and are kept for good.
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
					<option value="9" <cfif application.monthsToRetainVisitorLog eq 9>selected</cfif>>9</option>
					<option value="12" <cfif application.monthsToRetainVisitorLog eq 12>selected</cfif>>12</option>
					<option value="18" <cfif application.monthsToRetainVisitorLog eq 18>selected</cfif>>18</option>
					<option value="24" <cfif application.monthsToRetainVisitorLog eq 24>selected</cfif>>24</option>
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
					<option value="9" <cfif application.monthsToRetainVisitorLog eq 9>selected</cfif>>9</option>
					<option value="12" <cfif application.monthsToRetainVisitorLog eq 12>selected</cfif>>12</option>
					<option value="18" <cfif application.monthsToRetainVisitorLog eq 18>selected</cfif>>18</option>
					<option value="24" <cfif application.monthsToRetainVisitorLog eq 24>selected</cfif>>24</option>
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

	<!--- Visitor paths (2026-12-20, owner: "track the paths of an individual user by ip ... we could have a flag to turn it off too").
	Saved with the rest of Blog Options (saveBlogOptions, visitorPathsPosted); see models/services/VisitorPaths.cfc. --->
	<li>
		Visitor Paths
	<div class="k-content">
	<div style="padding: 15px;">
		<input type="hidden" name="visitorPathsPosted" value="1">
		<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
		<table id="visitorPathsTable" align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" style="table-layout: fixed">
		<colgroup><col style="width: 20%"><col></colgroup>
		<cfoutput>
		  <tr>
			<td colspan="2" class="#blockClass#">Follow one visitor through the site: their visits split into sessions, each page in order with its time, where they came from and where they left. Find them from their details in the Visitor Log, or by IP address (Logs, Visitor Paths). While this is on, the address of every page is kept with each visit too (a category, a tag, a search, a page), for as long as the visitor log keeps the visit. Only people who may open the Visitor Log see paths, and IP addresses are shown masked until asked for.</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="visitorPaths">Visitor paths:</label></td>
			<td class="#blockClass#"><input type="checkbox" class="k-checkbox" id="visitorPaths" name="visitorPaths" value="1"<cfif visitorPathSettings.on> checked</cfif>> <label for="visitorPaths">Keep and show visitor paths</label><span class="k-form-hint"> Off: nothing more is kept than the visitor log keeps now, and the paths are hidden. Turning it off deletes nothing.</span></td>
		  </tr>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">IP addresses are personal data (the GDPR, for example). The blog can mask the stored address of a visitor who hasn't been back for a while: 203.0.113.45 becomes 203.0.113.x. Their path still shows; the address can't be searched for any more. Banned addresses are never masked.</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="visitorPathsMaskDays">Mask IP addresses:</label></td>
			<td class="#blockClass#"><select id="visitorPathsMaskDays" name="visitorPathsMaskDays" style="width: 300px; max-width: 95%;"><cfloop list="0,7,30,90,180,365" index="maskChoice"><option value="#maskChoice#"<cfif visitorPathSettings.maskDays eq maskChoice> selected</cfif>>#maskChoice eq 0 ? "Never" : "After " & maskChoice & " days without a visit"#</option></cfloop></select></td>
		  </tr>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#"><strong>For your privacy policy</strong> (while this is on), for example: "When you visit this site we keep your IP address, your browser, the pages you open and the site that sent you, for #application.monthsToRetainVisitorLog# months, to keep the site secure and to see how it is read. Only the site's administrators can see them<cfif visitorPathSettings.maskDays gt 0>, and the address is shortened after #visitorPathSettings.maskDays# days without a visit</cfif>. Write to us to ask what we keep about you or to have it deleted."</td>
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
			<cfscript>
				thisContentClass = HtmlUtilsObj.getKendoClass('');
				// Set the colspan property for borders
				thisColSpan = "2";
			</cfscript>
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
				Galaxie works with the free Kendo Core. Check this only if you have your own Kendo UI Professional license, and give its folder below. <a href="https://galaxieblog.org/settings-and-options-explained#kendo" target="_blank" rel="noopener">Learn more</a> 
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
				Public pages always load the smaller Kendo Core; a post that needs a Professional widget loads it by itself. <a href="https://galaxieblog.org/settings-and-options-explained#kendo" target="_blank" rel="noopener">Learn more</a> 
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
				The web address of the folder that holds Kendo's js and styles folders, eg. /assets/libs/kendo/2021R1/. Change it only if you moved Kendo or use your own Professional license (2020 or later). <a href="https://galaxieblog.org/settings-and-options-explained#kendo" target="_blank" rel="noopener">Learn more</a>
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
						Azure Maps
	//************************************************************************************************--->
	<li>
		Azure Maps Library
	<div class="k-content">
	<div style="padding: 15px;">
		<table align="center" class="k-content adminBlocks" width="100%" cellpadding="2" cellspacing="0">
			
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
			  	Maps and routes in posts need an Azure Maps key. <a href="https://galaxieblog.org/settings-and-options-explained#maps" target="_blank" rel="noopener">Learn more</a>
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
		  <!--- Map requests a day (2026-12-24): the readers' maps come through the blog, with the key kept on the server. --->
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		<cfoutput>
		  <tr height="2px"><td align="left" valign="top" colspan="2" class="border #thisContentClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#thisContentClass#">Your key stays on your server. Readers' maps come through your blog, up to this many requests a day, so nobody can run up your Azure bill. One map usually makes a few dozen requests, and more when a reader moves it around. When the limit is reached, maps stay blank until midnight. Use 0 for no limit.</td>
		  </tr>
		  <tr>
			<td <cfif session.isMobile>colspan="2"<cfelse>align="right" style="width: 20%"</cfif> class="#thisContentClass#"><label for="mapRequestsPerDay">Map requests a day:</label></td>
		<cfif session.isMobile></tr><tr></cfif>
			<td <cfif session.isMobile>colspan="2"</cfif> class="#thisContentClass#"><input type="number" id="mapRequestsPerDay" name="mapRequestsPerDay" class="k-textbox" min="0" max="999999999" value="#application.blog.mapRequests.getDailyLimit()#" style="width: 130px;"></td>
		  </tr>
		  <!--- Journeys' weather and place search (2026-12-26). --->
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  <tr height="2px"><td align="left" valign="top" colspan="2" class="border #thisContentClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#thisContentClass#">Journeys can show the weather at each stop. In the United States it comes from the National Weather Service, free and without a key. Elsewhere it uses your Azure Maps key, up to this many requests a day. Azure's first 1,000 a month are free.</td>
		  </tr>
		  <tr>
			<td <cfif session.isMobile>colspan="2"<cfelse>align="right" style="width: 20%"</cfif> class="#thisContentClass#"><label for="weatherRequestsPerDay">Weather requests a day:</label></td>
		<cfif session.isMobile></tr><tr></cfif>
			<td <cfif session.isMobile>colspan="2"</cfif> class="#thisContentClass#"><input type="hidden" name="placeSearchPosted" value="1"><input type="number" id="weatherRequestsPerDay" name="weatherRequestsPerDay" class="k-textbox" min="0" max="999999" value="#application.blog.weather.getDailyLimit()#" style="width: 130px;"></td>
		  </tr>
		  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
		  <tr height="2px"><td align="left" valign="top" colspan="2" class="border #thisContentClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#thisContentClass#">Without an Azure Maps key, the Journey window finds places with Photon, a free search of OpenStreetMap. Your blog asks it, only while you search. Leave the address as it is unless you run your own Photon.</td>
		  </tr>
		  <tr>
			<td <cfif session.isMobile>colspan="2"<cfelse>align="right" style="width: 20%"</cfif> class="#thisContentClass#"><label for="placeSearchUrl">Place search address:</label></td>
		<cfif session.isMobile></tr><tr></cfif>
			<td <cfif session.isMobile>colspan="2"</cfif> class="#thisContentClass#"><input type="url" id="placeSearchUrl" name="placeSearchUrl" class="k-textbox" maxlength="300" value="#encodeForHTMLAttribute(application.blog.placeSearch.getAddress())#" style="width: 95%;"></td>
		  </tr>
		</cfoutput>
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
			  	Comments through Disqus instead of Galaxie's own. It needs your free Disqus keys. <a href="https://galaxieblog.org/settings-and-options-explained#disqus" target="_blank" rel="noopener">Learn more</a>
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
			<cfscript>
				thisContentClass = HtmlUtilsObj.getKendoClass('');
				// Set the colspan property for borders
				thisColSpan = "2";
			</cfscript>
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
				<p>The animation library that scenes use. It loads only on pages that need it. <a href="https://galaxieblog.org/settings-and-options-explained#greensock" target="_blank" rel="noopener">Learn more</a></p>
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
		  <cfscript>
			gsapLibrarySource = application.blog.getScenes().getSetting("librarySource", "cdn");
			gsapLocalFiles = application.blog.getScenes().getLocalLibraryFiles();
			gsapHasLocal = arrayFind(gsapLocalFiles, "gsap.min.js") and arrayFind(gsapLocalFiles, "ScrollTrigger.min.js");
			thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass);
		  </cfscript>
		  <tr height="1px"><td colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td></tr>
		  <tr>
			<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
				<p>Load it from Cloudflare's network (cdnjs), which is fast, with this server as a backup; or from this server only, if you'd rather visitors' browsers didn't contact a third party.<cfif not gsapHasLocal> This server doesn't have the files yet (assets/libs/gsap3/), so that choice isn't available.</cfif></p>
			</td>
		  </tr>
		  <!--- The two choices are their own row, the next color, with room between them (2026-12-10, owner). --->
		  <cfsilent><cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)></cfsilent>
		  <tr height="1px"><td colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td></tr>
		  <tr>
			<td align="right" valign="top" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 20%; padding-top: 10px;">Load GSAP from:</td>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" style="padding-top: 10px; padding-bottom: 10px;">
				<label style="display: block; margin-bottom: 10px;"><input type="radio" class="k-radio" name="gsapLibrarySource" value="cdn" onchange="saveGsapLibrarySource();"<cfif gsapLibrarySource neq "local" or not gsapHasLocal> checked</cfif>> Cloudflare (cdnjs), with this server as a backup</label>
				<label style="display: block;"><input type="radio" class="k-radio" name="gsapLibrarySource" value="local" onchange="saveGsapLibrarySource();"<cfif gsapLibrarySource eq "local" and gsapHasLocal> checked</cfif><cfif not gsapHasLocal> disabled</cfif>> This server only</label>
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
			  	<blockquote class="k-notification-warning"><p>Bing Maps retired for free accounts on June 30, 2025. If you have an enterprise account, Bing Maps for enterprise clients can still be used until June 30, 2028. If you're looking for map capabilities and you're not an enterprise customer, create an Azure Maps account and enter your key in the Azure Maps field above.</p></blockquote>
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

	<!--- The Submit area has a line above it, apart from the form (2026-12-10, owner); Notes below has its own line. --->
	<div style="margin-top: 16px; padding: 14px 0 6px; border-top: 1px solid rgba(128,128,128,.45);">
		<button id="optionsSubmit" name="optionsSubmit" class="k-button k-primary" type="button">Submit</button>
	</div>

	<!--- Notes (2026-10-22): a private note on these settings, at the bottom of the window. --->
	<cfscript>
		notesKind = "blogOptions";
		notesItemId = 1;
		notesLayout = "div";
	</cfscript><cfinclude template="adminNotes.cfm">
